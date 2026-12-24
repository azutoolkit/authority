module Authority
  # A link sent by mail: to confirm an address or to set a new password.
  class AccountToken
    include CQL::ActiveRecord::Model(String)
    db_context AuthorityDB, :account_tokens

    property user_id : String
    property purpose : String
    @[JSON::Field(ignore: true)]
    property token_digest : String
    property email : String
    property expires_at : Time
    property used_at : Time?
    property created_at : Time?
    property updated_at : Time?

    def initialize(@user_id : String, @purpose : String, @token_digest : String, @email : String, @expires_at : Time)
    end
  end
end
