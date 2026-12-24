module Authority
  # A code that stands in for the authenticator app, once.
  class RecoveryCode
    include CQL::ActiveRecord::Model(String)
    db_context AuthorityDB, :recovery_codes

    property user_id : String
    @[JSON::Field(ignore: true)]
    property code_digest : String
    property used_at : Time?
    property created_at : Time?
    property updated_at : Time?

    def initialize(@user_id : String, @code_digest : String)
    end
  end
end
