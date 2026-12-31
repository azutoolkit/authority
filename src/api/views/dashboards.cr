module Authority::API
  # A deployment whose dashboard may be looked at.
  @[JSON::Serializable::Options(emit_nulls: true)]
  struct DashboardTargetView
    include JSON::Serializable

    getter id : String
    getter name : String
    @[Azu::Doc("The address the application calls itself by: its REMOTE_DASHBOARD_URL")]
    getter resource : String
    getter max_minutes : Int32
    getter? enabled : Bool
    getter members : Array(DashboardMemberView)

    def initialize(target : DashboardTarget, @members : Array(DashboardMemberView))
      @id, @name, @resource = target.id!, target.name, target.resource
      @max_minutes, @enabled = target.max_minutes, target.enabled?
    end

    def self.list(targets : Array(DashboardTarget)) : Array(DashboardTargetView)
      return [] of DashboardTargetView if targets.empty?
      members = DashboardMember.where(target_id: targets.map(&.id!)).all
      users = Reference.users(members.map(&.user_id))
      targets.map do |target|
        own = members.select(&.target_id.==(target.id))
        new(target, own.compact_map { |member| users[member.user_id]?.try { |user| DashboardMemberView.new(user, member.may_ask?, member.may_approve?) } })
      end
    end
  end

  struct DashboardMemberView
    include JSON::Serializable

    getter user : Reference
    getter? may_ask : Bool
    getter? may_approve : Bool

    def initialize(@user : Reference, @may_ask : Bool, @may_approve : Bool)
    end
  end

  # Somebody asked to look at the dashboard of a deployment.
  @[JSON::Serializable::Options(emit_nulls: true)]
  struct DashboardRequestView
    include JSON::Serializable

    getter id : String
    getter target : Reference
    @[Azu::Doc("Who asked")]
    getter user : Reference
    getter reason : String
    getter ticket : String?
    getter minutes : Int32
    getter asked_at : Time
    @[Azu::Doc("How long it waits for an answer")]
    getter expires_at : Time
    @[Azu::Doc("waiting, active, refused, expired (nobody answered), ended or revoked")]
    getter status : String
    getter decided_by : Reference?
    getter decided_at : Time?
    getter note : String?
    getter ends_at : Time?
    @[Azu::Doc("Whether you may approve or refuse it now")]
    getter? can_decide : Bool
    @[Azu::Doc("Whether you may end it now")]
    getter? can_revoke : Bool

    def initialize(request : DashboardRequest, @target : Reference, @user : Reference, @decided_by : Reference?, approver : Bool, own : Bool, admin : Bool)
      @id, @reason, @ticket, @minutes = request.id!, request.reason, request.ticket, request.minutes
      @asked_at, @expires_at, @status = request.asked_at, request.expires_at, request.status
      @decided_at, @note, @ends_at = request.approved_at || request.refused_at, request.note, request.ends_at
      @can_decide = approver && !own && @status == "waiting"
      @can_revoke = (approver || own || admin) && @status.in?("waiting", "active")
    end

    # As *viewer* sees them.
    def self.list(requests : Array(DashboardRequest), viewer : User) : Array(DashboardRequestView)
      return [] of DashboardRequestView if requests.empty?
      targets = DashboardTarget.where(id: requests.map(&.target_id).uniq!).all.to_h { |target| {target.id!, Reference.new(target.id!, target.name)} }
      users = Reference.users(requests.flat_map { |request| [request.user_id, request.decided_by].compact })
      approves = DashboardMember.where(user_id: viewer.id!, may_approve: true).all.map(&.target_id)
      admin = viewer.role_level >= Role::Admin
      requests.compact_map do |request|
        target, user = targets[request.target_id]?, users[request.user_id]?
        next unless target && user
        new(request, target, user, request.decided_by.try { |id| users[id]? }, approves.includes?(request.target_id), request.user_id == viewer.id, admin)
      end
    end
  end
end
