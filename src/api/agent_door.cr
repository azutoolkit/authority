module Authority::API
  # The server's tools for agents, at `/mcp`: the routes of `routes.cr` that are open to agents, called through the same
  # router as the console's requests. Never reads a cookie. A tool that changes something waits for a person.
  class AgentDoor
    include HTTP::Handler

    PATH = "/mcp"
    # Calls a minute of one agent, then half a minute of waiting
    CALLS = Azu::Handler::Throttle::Limits.new(60, 30, 120)

    INSTRUCTIONS = "The administration of an Authority server: its accounts, applications, sessions and audit log. You act " \
                   "for a person and see what they may see. A tool that changes something waits until a person allows it in " \
                   "the console, at the page Agents: tell them, and do not call it again."

    @chain : HTTP::Handler

    def initialize
      @chain = HTTP::Server.build_middleware([Azu::Handler::Rescuer.new, gate, tools] of HTTP::Handler)
    end

    def call(context : HTTP::Server::Context)
      return call_next(context) unless context.request.path == PATH
      Azu.with_config(API.app.config) { @chain.call(context) }
    end

    private def gate : HTTP::Handler
      store = Azu::Handler::Throttle::Store::Redis.new(Authority.redis, "authority:agents:")
      Azu::Handler::AgentGate.new(paths: [PATH], store: store, rate_limits: CALLS, realm: "authority",
        unauthorized_message: "Send an agent token of your account, or an access token with the scope authority:read, as " \
                              "`Authorization: Bearer <token>`.") do |token, context|
        AgentCaller.of(token, context.client_ip).as(Azu::Auth::Agent?)
      end
    end

    private def tools : HTTP::Handler
      Azu::MCP::Handler.new(Azu::App.default, info: Azu::MCP::Info.new("authority", VERSION, "Authority"), path: PATH,
        instructions: INSTRUCTIONS, approval: ->AgentRequests.hold(Azu::MCP::Tool, Hash(String, JSON::Any), HTTP::Server::Context))
    end
  end
end

# A change that was allowed is made by the worker, as the agent that asked: if its token, its person or their permission
# is gone by then, nothing happens.
Azu::Runs.configure do |config|
  config.principal = ->(_actor : Azu::Runs::Actor, call : Azu::Runs::Snapshot) do
    access = call.roles.includes?(Authority::Role::Admin.name) ? Authority::AgentAccess::Write : Authority::AgentAccess::Read
    Authority::API::AgentCaller.again(call.id, access).as(Azu::Auth::Principal?)
  end
end
Azu::MCP.tasks = Authority::AgentRequests::Backend.new
