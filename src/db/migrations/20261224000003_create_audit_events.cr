# What happened, who did it and to what. Rows outlive the people and clients they name, so nothing here is a
# foreign key, and the names are kept as they were at the time.
class CreateAuditEvents < CQL::Migration(20261224000003_i64)
  def change
    create_table :audit_events do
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
      index [:action, :id]
      index [:actor_id, :id]
      index [:target_id, :id]
      index [:created_at]
      check "outcome IN ('pending', 'ok', 'refused', 'failed')", name: "audit_events_outcome_known"
    end
  end
end
