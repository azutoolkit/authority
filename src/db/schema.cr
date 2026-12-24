# Generated from the database by `azu db:migrate` and `azu db:rollback`: do not edit, change it with a migration.
# URL, adapter and pool settings come from CQL.config (src/initializers/cql_config.cr).
AuthorityDB = Azu::CQL.schema :authority_db do
  table :audit_events do
    primary :id, String, auto_increment: false
    text :action
    text :outcome
    text :actor_type
    text :actor_id, null: true
    text :actor_name, null: true
    text :target_type, null: true
    text :target_id, null: true
    text :target_name, null: true
    json :detail, null: true
    text :ip, null: true
    text :request_id, null: true
    timestamps
    check "((outcome)::text = ANY ((ARRAY['pending'::character varying, 'ok'::character varying, 'refused'::character varying, 'failed'::character varying])::text[]))", name: "audit_events_outcome_known"
    index [:action, :id]
    index [:actor_id, :id]
    index [:created_at]
    index [:target_id, :id]
  end

  table :cql_schema_migrations do
    primary :id, Int32
    text :name
    bigint :version, unique: true
    text :created_at, null: true
    text :updated_at, null: true
  end

  table :settings do
    primary :id, String, auto_increment: false
    text :name
    text :value
    text :updated_by, null: true
    timestamps
    index [:name], unique: true
  end

  table :user_sessions do
    primary :id, String, auto_increment: false
    text :user_id
    text :token_digest
    text :methods
    text :ip, null: true
    text :user_agent, null: true
    timestamp :authenticated_at
    timestamp :last_seen_at
    timestamp :expires_at
    timestamp :revoked_at, null: true
    timestamps
    index [:expires_at]
    index [:token_digest], unique: true
    index [:user_id]
    foreign_key [:user_id], references: :users, references_columns: [:id], on_delete: :cascade
  end

  table :users do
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
    check "((role)::text = ANY ((ARRAY['user'::character varying, 'viewer'::character varying, 'admin'::character varying, 'super_admin'::character varying])::text[]))", name: "users_role_known"
    index [:email], unique: true
    index [:role]
  end
end
