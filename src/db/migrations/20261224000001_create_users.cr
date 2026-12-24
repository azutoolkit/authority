# People who can sign in. `email` is stored trimmed and lower-cased (User normalizes it), so the unique index is
# case-insensitive in effect. `password_digest` is NULL for someone who only signs in with a social provider.
class CreateUsers < CQL::Migration(20261224000001_i64)
  def change
    create_table :users do
      primary :id, String, auto_increment: false
      text :email
      text :name
      text :password_digest, null: true
      text :role
      text :picture, null: true
      timestamp :email_verified_at, null: true
      timestamp :disabled_at, null: true
      integer :failed_sign_ins
      timestamp :locked_until, null: true
      timestamp :password_changed_at, null: true
      timestamp :last_signed_in_at, null: true
      timestamps
      index [:email], unique: true
      index [:role]
      check "role IN ('user', 'viewer', 'admin', 'super_admin')", name: "users_role_known"
    end
  end
end
