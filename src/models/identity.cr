module Authority
  # An account at another provider that signs in to this one. The provider's own id decides, never its email.
  class Identity
    include CQL::ActiveRecord::Model(String)
    db_context AuthorityDB, :identities

    property user_id : String
    property provider : String
    property uid : String
    property email : String?
    property last_used_at : Time?
    property created_at : Time?
    property updated_at : Time?

    def initialize(@user_id : String, @provider : String, @uid : String, @email : String? = nil)
    end
  end
end
