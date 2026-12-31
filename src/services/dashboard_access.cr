module Authority
  # Looking at the dev dashboard of a deployed application (azu's `azu/dev/remote`). A person signs in from a command line
  # as from any device, and says why; the code is good only once somebody else, whom the target names, approved it. The
  # token is for that target and that key alone, and ends with the approval.
  class DashboardAccess
    OBSERVE = "dashboard:observe"
    PREFIX  = "dashboard:"
    # How long a request waits for an answer
    WAITS   = 4.hours
    DEFAULT = 60
    REASON  = 10..300
    TICKET  = 0..100
    NOTE    = 0..200
    # Requests a person may make in an hour: each one mails people
    ASKING = 10
    # How long what ended stays in the list. The audit log keeps it
    KEPT = 90.days

    # Whether *scopes* are for a dashboard.
    def self.asked?(scopes : Array(String)) : Bool
      scopes.any?(&.starts_with?(PREFIX))
    end

    # Whether the device waits for this kind of approval, and not only for its owner.
    def self.device?(device : DeviceCode) : Bool
      asked?(WordList.parse(device.scopes))
    end

    # The request *device* was approved with, while that stands: nil for anything that must not have a token.
    def self.approved(device : DeviceCode) : DashboardRequest?
      request = device.dashboard_request_id.try { |id| DashboardRequest.find_by(id: id) } || return
      target = DashboardTargets.enabled(device.resource) || return
      return unless request.user_id == device.user_id && request.client_id == device.client_id && request.target_id == target.id
      request if holds?(request)
    end

    # Whether a token with a dashboard scope still counts: an approval of its person, for its target, that has not ended.
    def self.stands?(user_id : String, audience : Array(String), issued_at : Time) : Bool
      return false unless audience.size == 1
      target = DashboardTargets.enabled(audience.first) || return false
      DashboardRequest.where(target_id: target.id!, user_id: user_id).where.not(approved_at: nil).all.any? do |request|
        # Tokens carry whole seconds
        holds?(request) && request.tokens_valid_from.try { |start| issued_at.to_unix >= start.to_unix } == true
      end
    end

    # The requests *user* may see, newest first: their own, and those of the targets they approve. All of them for people
    # of the console.
    def self.visible_to(user : User, limit : Int32) : Array(DashboardRequest)
      return DashboardRequest.query.order_by(id: :desc).limit(limit).all if user.role_level.console?
      own = DashboardRequest.where(user_id: user.id!).order_by(id: :desc).limit(limit).all
      targets = DashboardMember.where(user_id: user.id!, may_approve: true).all.map(&.target_id)
      return own if targets.empty?
      theirs = DashboardRequest.where(target_id: targets).order_by(id: :desc).limit(limit).all
      (own + theirs).uniq!(&.id).sort_by!(&.id!).reverse!.first(limit)
    end

    # The request with this *id*, when *user* may see it.
    def self.visible?(id : String, user : User) : DashboardRequest?
      request = DashboardRequest.find_by(id: id) || return
      request if user.role_level.console? || request.user_id == user.id || approver?(request.target_id, user.id!)
    end

    # The people who may approve what *asker* asks: never the asker, and only accounts that can sign in.
    def self.approvers(target : DashboardTarget, asker : String) : Array(User)
      ids = DashboardMember.where(target_id: target.id!, may_approve: true).all.map(&.user_id) - [asker]
      ids.empty? ? [] of User : User.where(id: ids).all.select(&.enabled?)
    end

    def self.approver?(target_id : String, user_id : String) : Bool
      DashboardMember.where(target_id: target_id, user_id: user_id, may_approve: true).exists?
    end

    def self.prune(older_than : Time::Span = KEPT) : Nil
      limit = Azu::Clock.now - older_than
      DashboardRequest.where { asked_at < limit }.delete_all
    end

    # An approval that is running, of someone who may still ask.
    private def self.holds?(request : DashboardRequest) : Bool
      request.active? && DashboardMember.where(target_id: request.target_id, user_id: request.user_id, may_ask: true).exists?
    end

    def initialize(@actor : Actor)
      raise Forbidden.new("Only a person asks for or decides about production") unless @actor.user? && @actor.agent.nil?
    end

    # The target *device* wants to look at. Refused when the person has no business there.
    def target(device : DeviceCode) : DashboardTarget
      target = DashboardTargets.enabled(device.resource) || raise NotFound.new("The device names no deployment this server knows")
      asks = DashboardMember.where(target_id: target.id!, user_id: @actor.id.to_s, may_ask: true).exists?
      raise Forbidden.new("You are not one of those who may ask to look at #{target.name}. A super admin can add you") unless asks
      target
    end

    # What this person has open for the same thing, waiting or approved: the device can go on with it.
    def standing(device : DeviceCode, target : DashboardTarget) : DashboardRequest?
      open = DashboardRequest.where(target_id: target.id!, user_id: @actor.id.to_s, client_id: device.client_id, scopes: device.scopes)
        .order_by(id: :desc).all.select { |request| request.active? || request.waiting? }
      open.find(&.active?) || open.first?
    end

    # Asks the approvers of the target. The device waits until one of them answers.
    def ask(user : User, device : DeviceCode, reason : String, ticket : String?, minutes : Int32) : DashboardRequest
      raise Forbidden.new("Ask for yourself only") unless @actor.id == user.id
      target = target(device)
      reason, ticket = checked(target, reason, ticket, minutes)
      raise Conflict.new("You have a request for #{target.name} open already: go on with that one") if standing(device, target)
      approvers = DashboardAccess.approvers(target, user.id!)
      raise Conflict.new("Nobody else may approve access to #{target.name}. A super admin can add someone") if approvers.empty?
      Attempts.count!("dashboard.ask", user.id, ASKING, 1.hour)

      now = Azu::Clock.now
      request = DashboardRequest.new(target.id!, user.id!, device.client_id, device.scopes, reason, ticket, minutes, now, now + WAITS)
      Audit.critical("dashboard_access.ask", @actor, audited(target), {reason: reason, ticket: ticket, minutes: minutes, scopes: device.scopes}) do
        DashboardRequest.transaction do
          request.save!
          attach(device, request, request.expires_at, nil)
        end
      end
      remember_consent(user, device)
      approvers.each { |approver| UserMailer.new.dashboard_asked(approver, user, target, request).deliver_later }
      request
    end

    # Connects *device* to what the person has open already, after a command line that crashed or was closed. Whatever
    # used it before stops: its code, and its token.
    def go_on(user : User, device : DeviceCode) : DashboardRequest
      target = target(device)
      request = standing(device, target) || raise Conflict.new("What you had open has ended. Ask again")
      now = Azu::Clock.now
      Audit.critical("dashboard_access.continue", @actor, audited(target), {request_id: request.id}) do
        DashboardRequest.transaction do
          DeviceCode.where(dashboard_request_id: request.id!).delete_all
          if ends_at = request.ends_at
            request.update_columns(tokens_valid_from: now)
            attach(device, request, ends_at, now)
          else
            attach(device, request, request.expires_at, nil)
          end
        end
      end
      remember_consent(user, device)
      request
    end

    # Lets the person in until the time they asked for has passed.
    def approve(request : DashboardRequest, note : String = "") : Nil
      target = decidable(request)
      approver = User.find_by(id: @actor.id) || raise Forbidden.new("Sign in first")
      raise Forbidden.new("Turn two-factor authentication on first: whoever approves needs it") unless TwoFactor.enabled?(approver)
      raise Conflict.new("#{target.name} is disabled") unless target.enabled?
      now = Azu::Clock.now
      ends_at = now + {request.minutes, target.max_minutes}.min.minutes
      decide("dashboard_access.approve", request, target, note, {ends_at: ends_at}) do |text|
        won = answer(request, {:approved_at => now, :ends_at => ends_at, :tokens_valid_from => now, :decided_by => @actor.id, :note => text} of Symbol => DB::Any)
        DeviceCode.where(dashboard_request_id: request.id!, denied_at: nil).update_all(approved_at: now, expires_at: ends_at) if won
        won
      end
      tell(request, target, approver.email, ends_at)
    end

    def refuse(request : DashboardRequest, note : String = "") : Nil
      target = decidable(request)
      decide("dashboard_access.refuse", request, target, note, {request_id: request.id}) do |text|
        won = answer(request, {:refused_at => Azu::Clock.now, :decided_by => @actor.id, :note => text} of Symbol => DB::Any)
        drop_devices(request) if won
        won
      end
      tell(request, target, @actor.name.to_s, nil)
    end

    # Ends it at once: the deployment asks again within seconds. The person themselves may, whoever may approve, and an
    # administrator.
    def revoke(request : DashboardRequest) : Nil
      allowed = request.user_id == @actor.id || @actor.role >= Role::Admin || DashboardAccess.approver?(request.target_id, @actor.id.to_s)
      raise Forbidden.new("You may not end this") unless allowed
      target = DashboardTarget.find!(request.target_id)
      Audit.critical("dashboard_access.revoke", @actor, audited(target), {request_id: request.id, user_id: request.user_id}) do
        DashboardRequest.transaction do
          now = Azu::Clock.now
          won = Claim.won?(AuthorityDB.update.table(:dashboard_requests)
            .set({:revoked_at => now, :revoked_by => @actor.id} of Symbol => DB::Any)
            .where(id: request.id!, revoked_at: nil, refused_at: nil))
          raise Conflict.new("It has ended already") unless won
          drop_devices(request)
        end
      end
    end

    private def checked(target : DashboardTarget, reason : String, ticket : String?, minutes : Int32) : {String, String?}
      errors = {} of String => Array(String)
      reason, ticket = reason.strip, ticket.try(&.strip).presence
      errors["reason"] = ["must be #{REASON.begin} to #{REASON.end} characters on one line"] unless one_line?(reason, REASON)
      errors["ticket"] = ["must be at most #{TICKET.end} characters on one line"] unless one_line?(ticket.to_s, TICKET)
      range = DashboardTargets::MINUTES.begin..target.max_minutes
      errors["minutes"] = ["must be between #{range.begin} and #{range.end}"] unless range.includes?(minutes)
      raise Invalid.new(errors) unless errors.empty?
      {reason, ticket}
    end

    # The target of a request this person may decide about.
    private def decidable(request : DashboardRequest) : DashboardTarget
      raise Forbidden.new("Somebody else has to decide about your own request") if request.user_id == @actor.id
      raise Forbidden.new("You are not one of those who approve this") unless DashboardAccess.approver?(request.target_id, @actor.id.to_s)
      DashboardTarget.find!(request.target_id)
    end

    private def decide(action : String, request : DashboardRequest, target : DashboardTarget, note : String, detail : NamedTuple, & : String? -> Bool) : Nil
      raise Invalid.new("note", "must be at most #{NOTE.end} characters on one line") unless one_line?(note.strip, NOTE)
      text = note.strip.presence
      Audit.critical(action, @actor, audited(target), detail.merge({user_id: request.user_id, request: request.id, note: text})) do
        won = DashboardRequest.transaction { yield text }
        raise Conflict.new("It was decided already, or waited too long") unless won
      end
    end

    # One answer for each request, whoever comes first, while it still waits.
    private def answer(request : DashboardRequest, columns : Hash(Symbol, DB::Any)) : Bool
      now = Azu::Clock.now
      Claim.won?(AuthorityDB.update.table(:dashboard_requests).set(columns)
        .where(id: request.id!, approved_at: nil, refused_at: nil, revoked_at: nil).where { dashboard_requests.expires_at > now })
    end

    private def attach(device : DeviceCode, request : DashboardRequest, expires_at : Time, approved_at : Time?) : Nil
      now = Azu::Clock.now
      columns = {:dashboard_request_id => request.id, :user_id => request.user_id, :expires_at => expires_at, :approved_at => approved_at} of Symbol => DB::Any
      won = Claim.won?(AuthorityDB.update.table(:device_codes).set(columns)
        .where(id: device.id!, approved_at: nil, denied_at: nil, dashboard_request_id: nil).where { device_codes.expires_at > now })
      raise Invalid.new("code", "has expired. Start again on the device") unless won
    end

    # A code still waiting tells its device no; one that was approved is gone.
    private def drop_devices(request : DashboardRequest) : Nil
      DeviceCode.where(dashboard_request_id: request.id!, approved_at: nil).update_all(denied_at: Azu::Clock.now)
      DeviceCode.where(dashboard_request_id: request.id!).where.not(approved_at: nil).delete_all
    end

    private def remember_consent(user : User, device : DeviceCode) : Nil
      client = Client.enabled(device.client_id) || raise NotFound.new("The application is gone")
      Consents.grant(user, client, WordList.parse(device.scopes), @actor)
    end

    private def tell(request : DashboardRequest, target : DashboardTarget, by : String, ends_at : Time?) : Nil
      user = User.find_by(id: request.user_id) || return
      UserMailer.new.dashboard_decided(user, target, by, ends_at).deliver_later
    end

    private def one_line?(text : String, size : Range(Int32, Int32)) : Bool
      size.includes?(text.size) && !text.matches?(/\p{C}/)
    end

    private def audited(target : DashboardTarget) : Audit::Target
      Audit::Target.new("dashboard_target", target.id, target.name)
    end
  end
end
