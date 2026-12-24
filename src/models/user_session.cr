module Authority
  class UserSession
    include CQL::ActiveRecord::Model(String)
    db_context AuthorityDB, :user_sessions

    property user_id : String
    @[JSON::Field(ignore: true)]
    property token_digest : String
    # How the person proved who they are, space separated, in RFC 8176 names: "pwd", "pwd otp", "fed"
    property methods : String
    property ip : String?
    property user_agent : String?
    property authenticated_at : Time
    property last_seen_at : Time
    property expires_at : Time
    property revoked_at : Time?
    property created_at : Time?
    property updated_at : Time?

    def initialize(@user_id : String, @token_digest : String, @methods : String, @authenticated_at : Time,
                   @last_seen_at : Time, @expires_at : Time, @ip : String? = nil, @user_agent : String? = nil)
    end

    def amr : Array(String)
      methods.split
    end
  end
end
