module Authority
  # A token, code or token family that is spent or revoked. Kept until the token would have expired anyway.
  class TokenRevocation
    include CQL::ActiveRecord::Model(String)
    db_context AuthorityDB, :token_revocations

    property token_digest : String
    property expires_at : Time
    property created_at : Time?
    property updated_at : Time?

    def initialize(@token_digest : String, @expires_at : Time)
    end
  end
end
