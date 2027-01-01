module Authority
  # The audit log. Never pass a password, token, code or key: the log is read by people who may not see them.
  module Audit
    Log = ::Log.for("authority.audit")

    MAX_TEXT = 300

    record Target, type : String, id : String?, name : String? = nil do
      def self.user(user : User) : Target
        new("user", user.id, user.email)
      end
    end

    # Records something that has happened. A log that cannot be written is reported, and does not undo it.
    def self.record(action : String, actor : Actor, target : Target? = nil, outcome : String = "ok",
                    detail : NamedTuple? = nil) : Nil
      record!(action, actor, target, outcome, detail)
      tell_developers(action, outcome)
    rescue error : DB::Error | CQL::Error | IO::Error
      Log.error(exception: error) { "audit event #{action} could not be written" }
    end

    # Records something that must not happen unseen: raises when the log cannot be written.
    def self.record!(action : String, actor : Actor, target : Target? = nil, outcome : String = "ok",
                     detail : NamedTuple? = nil) : Nil
      write(action, actor, target, outcome, detail)
    end

    # Runs the block with a record of the attempt already written, so that a change of who has access can never happen
    # unseen: if the record cannot be written, the block does not run.
    def self.critical(action : String, actor : Actor, target : Target? = nil, detail : NamedTuple? = nil, &)
      event = write(action, actor, target, "pending", detail)
      begin
        result = yield event
      rescue error
        settle(event, error.is_a?(Refusal) ? "refused" : "failed")
        raise error
      end
      settle(event, "ok")
      result
    end

    # Text from outside, made safe to keep on one line of a log.
    def self.clean(text : String?, max : Int32 = MAX_TEXT) : String?
      text.try(&.scrub.gsub(/[\p{C}\p{Zl}\p{Zp}]/, "").[0, max])
    end

    private def self.write(action, actor, target, outcome, detail) : AuditEvent
      event = AuditEvent.new(action, outcome, actor.type)
      event.actor_id = actor.id
      event.actor_name = clean(actor.name)
      event.ip = clean(actor.ip)
      event.request_id = clean(actor.request_id)
      if agent = actor.agent
        event.agent_id, event.agent_name = agent.id, clean(agent.name)
      end
      if target
        event.target_type = target.type
        event.target_id = clean(target.id)
        event.target_name = clean(target.name)
      end
      event.detail = JSON.parse(detail.to_json) if detail
      event.save!
      event
    end

    # The Sessions view of `azu dev`. It takes no names, and nothing outside development.
    private def self.tell_developers(action : String, outcome : String) : Nil
      return unless event = {"session.sign_in" => "sign-in", "session.sign_out" => "sign-out"}[action]?
      Azu::Dev::IntegrationEvents.session(event, outcome == "ok" ? "accepted" : "rejected")
    end

    private def self.settle(event : AuditEvent, outcome : String) : Nil
      event.update_columns(outcome: outcome)
    rescue error : DB::Error | CQL::Error | IO::Error
      Log.error(exception: error) { "audit event #{event.id} (#{event.action}) stays pending, it was #{outcome}" }
    end
  end
end
