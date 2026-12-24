module Authority
  # A provider people may sign in with ("google", "github"), as registered there.
  class IdentityProvider
    include CQL::ActiveRecord::Model(String)
    db_context AuthorityDB, :identity_providers

    property name : String
    property provider_client_id : String
    @[JSON::Field(ignore: true)]
    property sealed_secret : String
    property options : JSON::Any?
    property disabled_at : Time?
    property created_at : Time?
    property updated_at : Time?

    def initialize(@name : String, @provider_client_id : String, @sealed_secret : String)
    end
  end
end
