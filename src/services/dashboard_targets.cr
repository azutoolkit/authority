module Authority
  # The deployments whose dev dashboard may be looked at, and who may ask and approve. A super admin's to change: it
  # decides who can see production.
  class DashboardTargets
    NAME    = /\A[a-z0-9][a-z0-9-]{0,62}\z/
    MINUTES = 15..240
    # How long another process may go on with the targets it read
    CACHE_FOR = 5.seconds

    record Input, name : String, resource : String, max_minutes : Int32 = MINUTES.end, enabled : Bool = true

    @@resources : Hash(String, Array(String))?
    @@read_at : Time::Instant?
    @@lock = Mutex.new

    # What each application may ask a token for, as Authly's configuration wants it: every target, for the applications
    # that may ask to look at dashboards.
    def self.resources : Hash(String, Array(String))
      @@lock.synchronize do
        read_at = @@read_at
        cached = @@resources
        return cached if cached && read_at && read_at.elapsed < CACHE_FOR
        @@read_at = Time.instant
        @@resources = read_resources
      end
    end

    def self.forget : Nil
      @@lock.synchronize { @@resources = nil }
    end

    def self.enabled(resource : String?) : DashboardTarget?
      DashboardTarget.find_by(resource: resource, disabled_at: nil) if resource
    end

    private def self.read_resources : Hash(String, Array(String))
      clients = Client.where(disabled_at: nil).all.select { |client| DashboardAccess.asked?(client.scope_list) }
      return {} of String => Array(String) if clients.empty?
      addresses = DashboardTarget.where(disabled_at: nil).all.map(&.resource)
      clients.to_h { |client| {client.id!, addresses} }
    end

    def initialize(@actor : Actor)
      raise Forbidden.new("Only a super admin says who may look at production") unless @actor.role.super_admin? && @actor.agent.nil?
    end

    def create(input : Input) : DashboardTarget
      check(input)
      target = DashboardTarget.new(input.name, input.resource, input.max_minutes)
      target.disabled_at = Azu::Clock.now unless input.enabled
      Audit.critical("dashboard_target.create", @actor, Audit::Target.new("dashboard_target", nil, input.name), summary(target)) do |event|
        unique { target.save! }
        event.update_columns(target_id: target.id)
      end
      target
    end

    # A target that is disabled, or gets another address, ends what was approved for it.
    def update(target : DashboardTarget, input : Input) : DashboardTarget
      check(input)
      before = summary(target)
      target.name, target.resource, target.max_minutes = input.name, input.resource, input.max_minutes
      target.disabled_at = input.enabled ? nil : (target.disabled_at || Azu::Clock.now)
      Audit.critical("dashboard_target.update", @actor, audited(target), {from: before, to: summary(target)}) do
        unique { target.save! }
      end
      target
    end

    def delete(target : DashboardTarget) : Nil
      Audit.critical("dashboard_target.delete", @actor, audited(target)) { target.delete! }
      DashboardTargets.forget
    end

    # Says what *user* may do about *target*. Neither takes them off it, and ends what they have open.
    def allow(target : DashboardTarget, user : User, ask : Bool, approve : Bool) : Nil
      detail = {user_id: user.id, email: user.email, may_ask: ask, may_approve: approve}
      Audit.critical("dashboard_target.member", @actor, audited(target), detail) do
        ask || approve ? put(target, user, ask, approve) : DashboardMember.where(target_id: target.id!, user_id: user.id!).delete_all
      end
    end

    private def put(target : DashboardTarget, user : User, ask : Bool, approve : Bool) : Nil
      now = Azu::Clock.now
      AuthorityDB.insert.into(:dashboard_members)
        .values(id: CQL::ULIDCompat.generate, target_id: target.id!, user_id: user.id!, may_ask: ask, may_approve: approve, created_at: now, updated_at: now)
        .on_conflict(:target_id, :user_id).do_update(:may_ask, :may_approve, :updated_at).commit
    end

    private def unique(&) : Nil
      yield
      DashboardTargets.forget
    rescue CQL::RecordNotUnique
      raise Conflict.new("There is a target with this name or address already")
    end

    private def check(input : Input) : Nil
      errors = {} of String => Array(String)
      errors["name"] = ["must be 1 to 63 small letters, digits or -"] unless input.name.matches?(NAME)
      errors["resource"] = ["must be the address the application calls itself by, as https://ledger-production.example.com"] unless origin?(input.resource)
      errors["max_minutes"] = ["must be between #{MINUTES.begin} and #{MINUTES.end}"] unless MINUTES.includes?(input.max_minutes)
      raise Invalid.new(errors) unless errors.empty?
    end

    # An address without a path, as the application checks its own REMOTE_DASHBOARD_URL. Plain http only for a machine
    # of its own.
    private def origin?(address : String) : Bool
      uri = URI.parse(address)
      return false unless (host = uri.host.presence) && uri.path.empty? && uri.query.nil? && uri.userinfo.nil? && uri.fragment.nil?
      uri.scheme == "https" || (uri.scheme == "http" && host.in?("localhost", "127.0.0.1", "[::1]"))
    rescue URI::Error
      false
    end

    private def summary(target : DashboardTarget)
      {name: target.name, resource: target.resource, max_minutes: target.max_minutes, enabled: target.enabled?}
    end

    private def audited(target : DashboardTarget) : Audit::Target
      Audit::Target.new("dashboard_target", target.id, target.name)
    end
  end
end
