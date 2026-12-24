# An agent that speaks MCP with a token, as a coding assistant does.
class McpAgent
  getter client : Azu::Testing::Client

  def initialize(token : String?)
    Azu::Handler::CSRF.default(defer_secret: true).next = nil
    @client = Azu::Testing::Client.new(handlers: Authority.handlers)
    @headers = HTTP::Headers{"Content-Type" => "application/json", "Accept" => "application/json, text/event-stream"}
    token.try { |text| @headers["Authorization"] = "Bearer #{text}" }
  end

  # An agent of *user*, with a token they made in the console.
  def self.of(user : Authority::User, access : Authority::AgentAccess = :read) : McpAgent
    new(token(user, access)[1])
  end

  def self.token(user : Authority::User, access : Authority::AgentAccess = :read) : {Authority::AgentToken, String}
    Authority::AgentTokens.new(Authority::Actor.user(user)).create(user, "Helper", access, 30)
  end

  def send(method : String, params = nil)
    message = params ? {jsonrpc: "2.0", id: 1, method: method, params: params} : {jsonrpc: "2.0", id: 1, method: method}
    client.request("POST", "/mcp", headers: @headers.dup, body: message.to_json)
  end

  def tools : Array(String)
    send("tools/list").json["result"]["tools"].as_a.map(&.["name"].as_s).sort!
  end

  # What the tool answered.
  def call(tool : String, arguments = {} of String => String) : JSON::Any
    answer = send("tools/call", {name: tool, arguments: arguments})
    raise "#{answer.status_code}: #{answer.body}" unless answer.status_code == 200
    answer.json["result"]? || raise answer.body
  end
end

# Runs the block beside a worker that makes the calls people allow.
def with_worker(&)
  Azu::Runs.store = JoobQPro::Workflows::Store.new # Redis was emptied since the last one
  worker = Azu::Runs.worker(activity_workers: 1, orchestrators: 1, scheduler: false).start
  begin
    yield
  ensure
    worker.stop
  end
end

# Waits until the block gives something, which another fiber has to do first.
def eventually(what : String, &)
  deadline = Time.instant + 10.seconds
  loop do
    found = yield
    return found if found
    raise "waited in vain for #{what}" if Time.instant > deadline
    sleep 20.milliseconds
  end
end
