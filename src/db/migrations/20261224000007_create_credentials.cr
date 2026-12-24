# The other ways to prove who someone is: a second factor, an account at another provider, a mailed link.
class CreateCredentials < CQL::Migration(20261224000007_i64)
  def change
    # Tokens issued to an account before this moment are no longer honoured (a changed password).
    add_column :users, :tokens_valid_from, Time, null: true

    # One authenticator app per account. `last_step` is the newest code used, so that no code works twice.
    create_table :authenticators do
      primary :id, String, auto_increment: false
      references :user, type: String, on_delete: :cascade
      text :sealed_secret
      bigint :last_step
      timestamp :confirmed_at, null: true
      timestamps
      index [:user_id], unique: true
    end

    create_table :recovery_codes do
      primary :id, String, auto_increment: false
      references :user, type: String, on_delete: :cascade
      text :code_digest
      timestamp :used_at, null: true
      timestamps
      index [:user_id, :code_digest], unique: true
    end

    create_table :identity_providers do
      primary :id, String, auto_increment: false
      text :name
      text :provider_client_id
      text :sealed_secret
      json :options, null: true
      timestamp :disabled_at, null: true
      timestamps
      index [:name], unique: true
    end

    create_table :identities do
      primary :id, String, auto_increment: false
      references :user, type: String, on_delete: :cascade
      text :provider
      text :uid
      text :email, null: true
      timestamp :last_used_at, null: true
      timestamps
      index [:provider, :uid], unique: true
      index [:user_id, :provider], unique: true
    end

    # Links sent by mail. Only the SHA-256 of a token is kept, and it works once.
    create_table :account_tokens do
      primary :id, String, auto_increment: false
      references :user, type: String, on_delete: :cascade
      text :purpose
      text :token_digest
      text :email
      timestamp :expires_at
      timestamp :used_at, null: true
      timestamps
      index [:token_digest], unique: true
      index [:expires_at]
      check "purpose IN ('verify_email', 'reset_password')", name: "account_tokens_purpose_known"
    end
  end
end
