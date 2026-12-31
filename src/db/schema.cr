# Generated from the database by `azu db:migrate` and `azu db:rollback`: do not edit, change it with a migration.
# URL, adapter and pool settings come from CQL.config (src/initializers/cql_config.cr).
AuthorityDB = Azu::CQL.schema :authority_db do
  table :account_tokens do
    primary :id, String, auto_increment: false
    text :user_id
    text :purpose
    text :token_digest
    text :email
    timestamp :expires_at
    timestamp :used_at, null: true
    timestamps
    check "((purpose)::text = ANY ((ARRAY['verify_email'::character varying, 'reset_password'::character varying])::text[]))", name: "account_tokens_purpose_known"
    index [:expires_at]
    index [:token_digest], unique: true
    index [:user_id]
    foreign_key [:user_id], references: :users, references_columns: [:id], on_delete: :cascade
  end

  table :agent_tokens do
    primary :id, String, auto_increment: false
    text :user_id
    text :name
    text :access
    text :token_digest
    text :hint
    timestamp :issued_at
    timestamp :expires_at
    timestamp :last_used_at, null: true
    timestamp :revoked_at, null: true
    timestamps
    check "((access)::text = ANY ((ARRAY['read'::character varying, 'write'::character varying])::text[]))", name: "agent_tokens_access_known"
    index [:token_digest], unique: true
    index [:user_id]
    foreign_key [:user_id], references: :users, references_columns: [:id], on_delete: :cascade
  end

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
    text :agent_id, null: true
    text :agent_name, null: true
    timestamps
    check "((outcome)::text = ANY ((ARRAY['pending'::character varying, 'ok'::character varying, 'refused'::character varying, 'failed'::character varying])::text[]))", name: "audit_events_outcome_known"
    index [:action, :id]
    index [:actor_id, :id]
    index [:created_at]
    index [:target_id, :id]
  end

  table :authenticators do
    primary :id, String, auto_increment: false
    text :user_id
    text :sealed_secret
    bigint :last_step
    timestamp :confirmed_at, null: true
    timestamps
    index [:user_id], unique: true
    foreign_key [:user_id], references: :users, references_columns: [:id], on_delete: :cascade
  end

  table :clients do
    primary :id, String, auto_increment: false
    text :name
    text :description, null: true
    text :homepage_uri, null: true
    text :logo_uri, null: true
    boolean :confidential
    text :secret_digest, null: true
    text :previous_secret_digest, null: true
    timestamp :previous_secret_expires_at, null: true
    timestamp :secret_changed_at, null: true
    text :redirect_uris
    text :post_logout_redirect_uris
    text :grant_types
    text :scopes
    text :created_by, null: true
    timestamp :disabled_at, null: true
    timestamp :tokens_valid_from, null: true
    timestamps
    check "(confidential = (secret_digest IS NOT NULL))", name: "clients_secret_when_confidential"
    index [:name]
  end

  table :consents do
    primary :id, String, auto_increment: false
    text :user_id
    text :client_id
    text :scopes
    timestamp :granted_at
    timestamp :revoked_at, null: true
    timestamps
    index [:client_id]
    index [:user_id]
    index [:user_id, :client_id], unique: true
    foreign_key [:client_id], references: :clients, references_columns: [:id], on_delete: :cascade
    foreign_key [:user_id], references: :users, references_columns: [:id], on_delete: :cascade
  end

  table :cql_schema_migrations do
    primary :id, Int32
    text :name
    bigint :version, unique: true
    text :created_at, null: true
    text :updated_at, null: true
  end

  table :dashboard_members do
    primary :id, String, auto_increment: false
    text :target_id
    text :user_id
    boolean :may_ask
    boolean :may_approve
    timestamps
    check "(may_ask OR may_approve)", name: "dashboard_members_may_something"
    index [:target_id]
    index [:target_id, :user_id], unique: true
    index [:user_id]
    foreign_key [:target_id], references: :dashboard_targets, references_columns: [:id], on_delete: :cascade
    foreign_key [:user_id], references: :users, references_columns: [:id], on_delete: :cascade
  end

  table :dashboard_requests do
    primary :id, String, auto_increment: false
    text :target_id
    text :user_id
    text :client_id
    text :scopes
    text :reason
    text :ticket, null: true
    integer :minutes
    timestamp :asked_at
    timestamp :expires_at
    timestamp :approved_at, null: true
    timestamp :refused_at, null: true
    text :decided_by, null: true
    text :note, null: true
    timestamp :ends_at, null: true
    timestamp :tokens_valid_from, null: true
    timestamp :revoked_at, null: true
    text :revoked_by, null: true
    timestamps
    check "((approved_at IS NULL) = (ends_at IS NULL))", name: "dashboard_requests_approval_ends"
    check "((decided_by IS NULL) OR ((decided_by)::text <> (user_id)::text))", name: "dashboard_requests_decided_by_someone_else"
    check "(NOT ((approved_at IS NOT NULL) AND (refused_at IS NOT NULL)))", name: "dashboard_requests_one_decision"
    index [:client_id]
    index [:target_id]
    index [:target_id, :user_id]
    index [:user_id]
    foreign_key [:client_id], references: :clients, references_columns: [:id], on_delete: :cascade
    foreign_key [:target_id], references: :dashboard_targets, references_columns: [:id], on_delete: :cascade
    foreign_key [:user_id], references: :users, references_columns: [:id], on_delete: :cascade
  end

  table :dashboard_targets do
    primary :id, String, auto_increment: false
    text :name
    text :resource
    integer :max_minutes
    timestamp :disabled_at, null: true
    timestamps
    index [:name], unique: true
    index [:resource], unique: true
  end

  table :device_codes do
    primary :id, String, auto_increment: false
    text :client_id
    text :user_id, null: true
    text :device_digest
    text :user_code
    text :scopes
    integer :poll_interval
    timestamp :last_polled_at, null: true
    timestamp :approved_at, null: true
    timestamp :denied_at, null: true
    timestamp :expires_at
    text :resource, null: true
    text :dpop_jkt, null: true
    text :dashboard_request_id, null: true
    timestamps
    check "(NOT ((approved_at IS NOT NULL) AND (denied_at IS NOT NULL)))", name: "device_codes_one_decision"
    index [:client_id]
    index [:device_digest], unique: true
    index [:expires_at]
    index [:user_code], unique: true
    index [:user_id]
    foreign_key [:client_id], references: :clients, references_columns: [:id], on_delete: :cascade
    foreign_key [:user_id], references: :users, references_columns: [:id], on_delete: :cascade
  end

  table :identities do
    primary :id, String, auto_increment: false
    text :user_id
    text :provider
    text :uid
    text :email, null: true
    timestamp :last_used_at, null: true
    timestamps
    index [:provider, :uid], unique: true
    index [:user_id]
    index [:user_id, :provider], unique: true
    foreign_key [:user_id], references: :users, references_columns: [:id], on_delete: :cascade
  end

  table :identity_providers do
    primary :id, String, auto_increment: false
    text :name
    text :provider_client_id
    text :sealed_secret
    json :options, null: true
    timestamp :disabled_at, null: true
    timestamps
    index [:name], unique: true
  end

  table :recovery_codes do
    primary :id, String, auto_increment: false
    text :user_id
    text :code_digest
    timestamp :used_at, null: true
    timestamps
    index [:user_id]
    index [:user_id, :code_digest], unique: true
    foreign_key [:user_id], references: :users, references_columns: [:id], on_delete: :cascade
  end

  table :scopes do
    primary :id, String, auto_increment: false
    text :name
    text :description
    timestamps
    index [:name], unique: true
  end

  table :settings do
    primary :id, String, auto_increment: false
    text :name
    text :value
    text :updated_by, null: true
    timestamps
    index [:name], unique: true
  end

  table :signing_keys do
    primary :id, String, auto_increment: false
    text :public_pem
    text :sealed_private_pem
    timestamp :signs_from
    timestamps
    index [:signs_from]
  end

  table :token_revocations do
    primary :id, String, auto_increment: false
    text :token_digest
    timestamp :expires_at
    timestamps
    index [:expires_at]
    index [:token_digest], unique: true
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
    timestamp :tokens_valid_from, null: true
    timestamps
    check "((role)::text = ANY ((ARRAY['user'::character varying, 'viewer'::character varying, 'admin'::character varying, 'super_admin'::character varying])::text[]))", name: "users_role_known"
    index [:email], unique: true
    index [:role]
  end
end
