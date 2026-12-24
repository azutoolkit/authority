module Authority
  # The changes agents asked for. Each is a durable run (`azu/runs`) that waits until a person allows it, for at most a
  # day; the worker then makes the call as the agent, if it may still act.
  class AgentRequests
    RUN  = Azu::MCP::Tasks::RUN
    STEP = Azu::MCP::Tasks::CONFIRM
    # How many of one agent may wait
    MAX_WAITING = 20
    # How many the console shows
    SHOWN = 100
    KEPT  = 30.days

    record One, id : String, tool : String, arguments : Hash(String, JSON::Any), agent_id : String, agent_name : String?,
      user_id : String?, asked_at : Time, status : String, decided_by : String?, decided_at : Time?, note : String?,
      error : String? do
      # Whether a person has yet to decide
      def open? : Bool
        status.in?("queued", "waiting")
      end

      # The id of the record the call is about
      def subject : String?
        arguments["id"]?.try(&.as_s?)
      end
    end

    def initialize(@actor : Actor)
    end

    # The newest first.
    def self.list : Array(One)
      filter = JoobQPro::Workflows::Filter.new.workflow(RUN)
      Azu::Runs.client.list(filter, 0, SHOWN).compact_map { |state| read(state) }
    end

    def self.find(id : String) : One?
      state = Azu::Runs.state(id)
      read(state) if state && state.name == RUN
    end

    # Called for a tool that needs a person's word. It never says yes here: the call is put where a person decides, and
    # the agent is told so. The same call twice asks once.
    def self.hold(tool : Azu::MCP::Tool, arguments : Hash(String, JSON::Any), context : HTTP::Server::Context) : Bool
      caller = context.principal?.as?(API::AgentCaller) || return false
      return false if open_of(caller).any? { |one| one.tool == tool.name && one.arguments == arguments }
      Azu::MCP.tasks.try(&.start(tool, arguments, context, Azu::MCP::TaskSettings.new))
      false
    end

    # Refuses what need not trouble a person: a call that could not be made anyway, or one of too many.
    def self.check!(context : HTTP::Server::Context) : Nil
      caller = context.principal?.as?(API::AgentCaller)
      unless caller && caller.role >= Role::Admin
        raise Azu::Response::AuthorizationError.new("This agent may only read, or the person it acts for may not make changes")
      end
      return if open_of(caller).size < MAX_WAITING
      raise Azu::Response::RateLimitError.new(message: "#{MAX_WAITING} changes of this agent wait for a person already")
    end

    # Clients that know MCP tasks start such a run themselves, and come here only.
    class Backend < Azu::MCP::Tasks::Backend
      def start(tool : Azu::MCP::Tool, arguments : Hash(String, JSON::Any), context : HTTP::Server::Context,
                settings : Azu::MCP::TaskSettings) : Azu::OpenAPI::Map
        AgentRequests.check!(context)
        super
      end

      def start_extension(tool : Azu::MCP::Tool, arguments : Hash(String, JSON::Any), context : HTTP::Server::Context,
                          settings : Azu::MCP::TaskSettings) : Azu::OpenAPI::Map
        AgentRequests.check!(context)
        super
      end
    end

    private def self.open_of(caller : API::AgentCaller) : Array(One)
      list.select { |one| one.agent_id == caller.id && one.open? }
    end

    # A person's yes or no. *principal* is who that is; an agent is refused.
    def decide(request : One, principal : Azu::Auth::Principal, allow : Bool, note : String? = nil) : Nil
      raise Forbidden.new("Only an administrator decides what agents may change") unless @actor.role >= Role::Admin && @actor.agent.nil?
      raise Conflict.new("The worker has not taken this request up yet. Try again in a moment") if request.status == "queued"
      raise Conflict.new("This request does not wait for a decision any more") unless request.open?
      note = Audit.clean(note.presence)
      target = Audit::Target.new("agent_request", request.id, request.tool)
      detail = {agent: request.agent_name, user_id: request.user_id, arguments: request.arguments, note: note}
      Audit.critical(allow ? "agent_request.allow" : "agent_request.decline", @actor, target, detail) do
        Azu::Runs.approve(request.id, STEP, principal: principal, approve: allow, note: note)
      rescue Azu::Runs::NotFound | Azu::Runs::Refused
        raise Conflict.new("This request does not wait for a decision any more")
      end
    end

    # Forgets the ones that ended long ago; the audit log keeps what was decided.
    def self.prune : Nil
      Azu::Runs.client.prune(Azu::Clock.now - KEPT)
    end

    private def self.read(state : JoobQPro::Workflows::State) : One?
      call = Azu::MCP::Tasks::Call.from_json(state.input.to_json)
      decision = decision_of(state)
      status, error = status_of(state, decision)
      One.new(state.workflow_id, call.tool, call.arguments, call.caller.id, call.caller.name, call.caller.delegator.try(&.id),
        Time.unix_ms(state.started_at || 0_i64), status, decision.try(&.by), decision.try { |made| Time.unix_ms(made.at) },
        decision.try(&.note), error)
    rescue error : JSON::ParseException
      Log.warn(exception: error) { "the run #{state.workflow_id} is not a call this version understands" }
      nil
    end

    # queued (the worker has not taken it up yet), waiting, running, done, declined, expired, failed or cancelled; why.
    private def self.status_of(state : JoobQPro::Workflows::State, decision : Azu::Runs::Decision?) : {String, String?}
      status, message = Azu::MCP::Tasks.status_of(state)
      case status
      when "completed" then {"done", nil}
      when "cancelled" then {"cancelled", nil}
      when "failed"
        return {"expired", nil} unless decision
        decision.approve? ? {"failed", message} : {"declined", nil}
      else
        return {"running", nil} if decision
        {state.steps[STEP]?.try(&.status.waiting?) ? "waiting" : "queued", nil}
      end
    end

    private def self.decision_of(state : JoobQPro::Workflows::State) : Azu::Runs::Decision?
      answer = state.steps[STEP]?.try(&.output)
      Azu::Runs::Decision.from_json(answer.to_json) if answer && answer.as_h?
    end
  end
end
