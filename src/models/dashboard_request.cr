require "./record"

module Authority
  # Somebody asked to look at the dashboard of a target, and what became of it.
  class DashboardRequest
    include Record

    property target_id : String
    property user_id : String
    property client_id : String
    property scopes : String
    property reason : String
    property ticket : String?
    # How long they asked for
    property minutes : Int32
    property asked_at : Time
    # Nobody can approve it after this
    property expires_at : Time
    property approved_at : Time?
    property refused_at : Time?
    property decided_by : String?
    property note : String?
    # When the access ends, set with the approval
    property ends_at : Time?
    # Tokens issued before this moment no longer count: the person connected again
    property tokens_valid_from : Time?
    property revoked_at : Time?
    property revoked_by : String?
    property created_at : Time?
    property updated_at : Time?

    def initialize(@target_id : String, @user_id : String, @client_id : String, @scopes : String, @reason : String,
                   @ticket : String?, @minutes : Int32, @asked_at : Time, @expires_at : Time)
    end

    # waiting, active, refused, expired (nobody answered), ended or revoked
    def status(now : Time = Azu::Clock.now) : String
      return "refused" if refused_at
      return "revoked" if revoked_at
      if ends_at = self.ends_at
        return ends_at > now ? "active" : "ended"
      end
      expires_at > now ? "waiting" : "expired"
    end

    def active?(now : Time = Azu::Clock.now) : Bool
      status(now) == "active"
    end

    def waiting?(now : Time = Azu::Clock.now) : Bool
      status(now) == "waiting"
    end
  end
end
