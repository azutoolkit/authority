module Authority::API
  # An agent that calls for a person, with the person's role as it is now, cut to what the agent was given.
  class AgentCaller < Azu::Auth::Agent
    getter user : User
    getter access : AgentAccess
    # The program, as the audit log names it
    getter program : Actor::Agent
    getter ip : String?

    # The agent a token acts for, or nil when the token does not count.
    def self.of(token : String, ip : String? = nil) : AgentCaller?
      if token.starts_with?(AgentTokens::PREFIX)
        found = AgentTokens.find(token) || return
        AgentTokens.used(found[0])
        new(found[0], found[1], ip)
      else
        OAuth::Delegation.bearer(token).try { |bearer| new(bearer, ip) }
      end
    end

    # The agent of a call that waited, if it may still act. *id* is what `id` was when it called.
    def self.again(id : String, access : AgentAccess) : AgentCaller?
      kind, subject, person = id.split(':', 3).concat(["", ""]).first(3)
      case kind
      when "token"
        found = AgentToken.find_by(id: subject).try { |token| AgentTokens.standing(token) } || return
        new(found[0], found[1])
      when "client"
        OAuth::Delegation.standing(person, subject, access).try { |bearer| new(bearer) }
      end
    end

    def self.new(token : AgentToken, user : User, ip : String? = nil) : AgentCaller
      new("token:#{token.id}", Actor::Agent.new(token.id!, token.name), user, AgentAccess.parse(token.access), ip)
    end

    # One application acts for many people, so the person is part of who this is.
    def self.new(bearer : OAuth::Delegation::Bearer, ip : String? = nil) : AgentCaller
      program = Actor::Agent.new(bearer.client.id!, bearer.client.name)
      new("client:#{program.id}:#{bearer.user.id}", program, bearer.user, bearer.access, ip)
    end

    def initialize(id : String, @program : Actor::Agent, @user : User, @access : AgentAccess, @ip : String?)
      super(id, @program.name, [role.name], delegator: Azu::Auth::Identity.new(@user.id!, @user.email, [role.name]))
    end

    def role : Role
      @access.limit(@user.role_level)
    end

    # The person is held to what this server asks of them in the console too.
    def enrolment_pending? : Bool
      Authority::TwoFactor.required?(@user) && !Authority::TwoFactor.enabled?(@user)
    end

    def actor : Actor
      Actor.new("user", role, @user.id, @user.email, @ip, Azu::RequestContext.current_id, @program)
    end
  end
end
