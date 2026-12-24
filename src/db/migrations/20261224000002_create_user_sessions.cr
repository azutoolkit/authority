# One row per sign-in. The browser holds the token; only its SHA-256 is stored, so a copy of this table opens nothing.
class CreateUserSessions < CQL::Migration(20261224000002_i64)
  def change
    create_table :user_sessions do
      primary :id, String, auto_increment: false
      references :user, type: String, on_delete: :cascade
      text :token_digest
      text :methods
      text :ip, null: true
      text :user_agent, null: true
      timestamp :authenticated_at
      timestamp :last_seen_at
      timestamp :expires_at
      timestamp :revoked_at, null: true
      timestamps
      index [:token_digest], unique: true
      index [:expires_at]
    end
  end
end
