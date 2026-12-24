module Authority
  # A key pair that signs tokens; its `id` is the `kid` they carry.
  class SigningKey
    include CQL::ActiveRecord::Model(String)
    db_context AuthorityDB, :signing_keys

    property public_pem : String
    @[JSON::Field(ignore: true)]
    property sealed_private_pem : String
    property signs_from : Time
    property created_at : Time?
    property updated_at : Time?

    def initialize(@public_pem : String, @sealed_private_pem : String, @signs_from : Time)
    end
  end
end
