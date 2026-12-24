module Authority
  class AuditEvent
    include CQL::ActiveRecord::Model(String)
    db_context AuthorityDB, :audit_events

    property action : String
    property outcome : String
    property actor_type : String
    property actor_id : String?
    property actor_name : String?
    # The agent that did it for the actor
    property agent_id : String?
    property agent_name : String?
    property target_type : String?
    property target_id : String?
    property target_name : String?
    property detail : JSON::Any?
    property ip : String?
    property request_id : String?
    property created_at : Time?
    property updated_at : Time?

    def initialize(@action : String, @outcome : String, @actor_type : String)
    end
  end
end
