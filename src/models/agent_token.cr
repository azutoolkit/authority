module Authority
  # A token a person made for an agent that acts for them. Only its digest is kept.
  class AgentToken
    include CQL::ActiveRecord::Model(String)
    db_context AuthorityDB, :agent_tokens

    property user_id : String
    property name : String
    property access : String
    @[JSON::Field(ignore: true)]
    property token_digest : String
    # The last characters, to tell one from another
    property hint : String
    property issued_at : Time
    property expires_at : Time
    property last_used_at : Time?
    property revoked_at : Time?
    property created_at : Time?
    property updated_at : Time?

    def initialize(@user_id : String, @name : String, @access : String, @token_digest : String, @hint : String,
                   @issued_at : Time, @expires_at : Time)
    end

    def live?(now : Time = Azu::Clock.now) : Bool
      revoked_at.nil? && expires_at > now
    end
  end
end
