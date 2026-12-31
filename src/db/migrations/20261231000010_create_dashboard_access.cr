# Who may look at the dev dashboard of a deployed application, and each time somebody asked to.
class CreateDashboardAccess < CQL::Migration(20261231000010_i64)
  def change
    # `resource` is the address the deployment calls itself by (REMOTE_DASHBOARD_URL): the audience of its tokens.
    create_table :dashboard_targets do
      primary :id, String, auto_increment: false
      text :name
      text :resource
      integer :max_minutes
      timestamp :disabled_at, null: true
      timestamps
      index [:name], unique: true
      index [:resource], unique: true
    end

    create_table :dashboard_members do
      primary :id, String, auto_increment: false
      references :target, to: :dashboard_targets, type: String, on_delete: :cascade
      references :user, type: String, on_delete: :cascade
      boolean :may_ask
      boolean :may_approve
      timestamps
      index [:target_id, :user_id], unique: true
      index [:user_id]
      check "may_ask OR may_approve", name: "dashboard_members_may_something"
    end

    # `expires_at` is how long it waits for an answer, `ends_at` when the access ends once it was approved.
    create_table :dashboard_requests do
      primary :id, String, auto_increment: false
      references :target, to: :dashboard_targets, type: String, on_delete: :cascade
      references :user, type: String, on_delete: :cascade
      references :client, type: String, on_delete: :cascade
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
      index [:target_id, :user_id]
      index [:user_id]
      check "NOT (approved_at IS NOT NULL AND refused_at IS NOT NULL)", name: "dashboard_requests_one_decision"
      check "decided_by IS NULL OR decided_by <> user_id", name: "dashboard_requests_decided_by_someone_else"
      check "(approved_at IS NULL) = (ends_at IS NULL)", name: "dashboard_requests_approval_ends"
    end

    add_column :device_codes, :resource, String, null: true
    add_column :device_codes, :dpop_jkt, String, null: true
    add_column :device_codes, :dashboard_request_id, String, null: true
  end
end
