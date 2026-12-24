# What the OAuth endpoints keep: who allowed which application, tokens that are spent or revoked, devices waiting for a
# person, and the keys tokens are signed with.
class CreateGrants < CQL::Migration(20261224000006_i64)
  def change
    create_table :consents do
      primary :id, String, auto_increment: false
      references :user, type: String, on_delete: :cascade
      references :client, type: String, on_delete: :cascade
      text :scopes
      timestamp :granted_at
      timestamp :revoked_at, null: true
      timestamps
      index [:user_id, :client_id], unique: true
    end

    # `token_digest` is the SHA-256 of the token's id. A row means the token is spent or revoked.
    create_table :token_revocations do
      primary :id, String, auto_increment: false
      text :token_digest
      timestamp :expires_at
      timestamps
      index [:token_digest], unique: true
      index [:expires_at]
    end

    create_table :device_codes do
      primary :id, String, auto_increment: false
      references :client, type: String, on_delete: :cascade
      references :user, type: String, on_delete: :cascade, null: true
      text :device_digest
      text :user_code
      text :scopes
      integer :poll_interval
      timestamp :last_polled_at, null: true
      timestamp :approved_at, null: true
      timestamp :denied_at, null: true
      timestamp :expires_at
      timestamps
      index [:device_digest], unique: true
      index [:user_code], unique: true
      index [:expires_at]
      check "NOT (approved_at IS NOT NULL AND denied_at IS NOT NULL)", name: "device_codes_one_decision"
    end

    create_table :signing_keys do
      primary :id, String, auto_increment: false
      text :public_pem
      text :sealed_private_pem
      timestamp :signs_from
      timestamps
      index [:signs_from]
    end
  end
end
