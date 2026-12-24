module Authority
  # The authenticator app of an account. It counts once `confirmed_at` is set.
  class Authenticator
    include CQL::ActiveRecord::Model(String)
    db_context AuthorityDB, :authenticators

    property user_id : String
    @[JSON::Field(ignore: true)]
    property sealed_secret : String
    property last_step : Int64 = 0_i64
    property confirmed_at : Time?
    property created_at : Time?
    property updated_at : Time?

    def initialize(@user_id : String, @sealed_secret : String)
    end
  end
end
