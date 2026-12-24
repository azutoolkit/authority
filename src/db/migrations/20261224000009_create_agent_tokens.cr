# Fixed tokens people give to the agents that act for them, and the agent's name in the audit log.
class CreateAgentTokens < CQL::Migration(20261224000009_i64)
  def change
    create_table :agent_tokens do
      primary :id, String, auto_increment: false
      references :user, type: String, on_delete: :cascade
      text :name
      text :access
      text :token_digest
      text :hint
      timestamp :issued_at
      timestamp :expires_at
      timestamp :last_used_at, null: true
      timestamp :revoked_at, null: true
      timestamps
      index [:token_digest], unique: true
      index [:user_id]
      check "access IN ('read', 'write')", name: "agent_tokens_access_known"
    end

    add_column :audit_events, :agent_id, String, null: true
    add_column :audit_events, :agent_name, String, null: true
  end
end
