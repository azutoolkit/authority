module Authority::API
  @[JSON::Serializable::Options(emit_nulls: true)]
  struct AgentTokenView
    include JSON::Serializable

    getter id : String
    getter user : Reference
    getter name : String
    @[Azu::Doc("read, or write: also ask for changes, which wait for a person")]
    getter access : String
    @[Azu::Doc("The last characters of the token")]
    getter hint : String
    getter issued_at : Time
    getter expires_at : Time
    getter last_used_at : Time?
    getter? expired : Bool

    def initialize(token : AgentToken, @user : Reference)
      @id, @name, @access, @hint = token.id!, token.name, token.access, token.hint
      @issued_at, @expires_at, @last_used_at = token.issued_at, token.expires_at, token.last_used_at
      @expired = !token.live?
    end

    def self.list(tokens : Array(AgentToken)) : Array(AgentTokenView)
      users = Reference.users(tokens.map(&.user_id))
      tokens.compact_map { |token| users[token.user_id]?.try { |user| new(token, user) } }
    end
  end

  # A new token with its text, which is shown this once.
  struct AgentTokenSecretView
    include JSON::Serializable

    getter token : AgentTokenView
    getter secret : String

    def initialize(token : AgentToken, user : User, @secret : String)
      @token = AgentTokenView.new(token, Reference.new(user.id!, user.email))
    end
  end

  # A change an agent asked for.
  @[JSON::Serializable::Options(emit_nulls: true)]
  struct AgentRequestView
    include JSON::Serializable

    getter id : String
    @[Azu::Doc("The tool the agent called, such as users_unlock")]
    getter tool : String
    getter arguments : JSON::Any
    @[Azu::Doc("The account or application the call is about, while there is one")]
    getter target : Reference?
    getter agent : String?
    @[Azu::Doc("Whom the agent acts for")]
    getter user : Reference?
    getter asked_at : Time
    @[Azu::Doc("queued (for the worker), waiting (for a person), running, done, declined, expired, failed or cancelled")]
    getter status : String
    getter decided_by : Reference?
    getter decided_at : Time?
    getter note : String?
    getter error : String?

    def initialize(request : AgentRequests::One, users : Hash(String, Reference), clients : Hash(String, Reference))
      @id, @tool, @agent = request.id, request.tool, request.agent_name
      @arguments = JSON::Any.new(request.arguments)
      @target = request.subject.try { |id| users[id]? || clients[id]? }
      @user = request.user_id.try { |id| users[id]? }
      @asked_at, @status, @note, @error = request.asked_at, request.status, request.note, request.error
      @decided_by, @decided_at = request.decided_by.try { |id| users[id]? }, request.decided_at
    end

    def self.list(requests : Array(AgentRequests::One)) : Array(AgentRequestView)
      users = Reference.users(requests.flat_map { |one| [one.user_id, one.decided_by, one.subject].compact })
      clients = Reference.clients(requests.compact_map(&.subject))
      requests.map { |one| new(one, users, clients) }
    end
  end
end
