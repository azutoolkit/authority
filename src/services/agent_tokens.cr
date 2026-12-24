module Authority
  # Fixed tokens for agents that cannot sign in with OAuth. A token acts for the person who made it and stops with
  # them: when they lose their role, change their password or are disabled.
  class AgentTokens
    PREFIX   = "agt_"
    MAX_DAYS = 365
    # How many live ones a person may have
    MAX_LIVE = 20
    # How stale `last_used_at` may get before a call writes it again
    USED_EVERY = 1.minute

    def initialize(@actor : Actor)
    end

    # Makes a token for *user* and returns it with its text, which is shown this once.
    def create(user : User, name : String, access : AgentAccess, days : Int32) : {AgentToken, String}
      raise Forbidden.new("Only your own account can make tokens for your agents") unless @actor.id == user.id && @actor.agent.nil?
      raise Forbidden.new("Agents act for people who may open the console") unless user.role_level.console?
      name = name.strip
      raise Invalid.new("name", "must be 1 to 60 characters on one line") if name.empty? || name.size > 60 || name.matches?(/\p{C}/)
      raise Invalid.new("days", "must be 1 to #{MAX_DAYS}") unless 1 <= days <= MAX_DAYS
      now = Azu::Clock.now
      live = AgentToken.where(user_id: user.id!, revoked_at: nil).where { expires_at > now }.count
      raise Conflict.new("You have #{MAX_LIVE} tokens: revoke one you no longer use first") if live >= MAX_LIVE

      text = Azu::Auth::AgentToken.generate(PREFIX)
      token = AgentToken.new(user.id!, name, access.name, Digests.of(text), Azu::Auth::AgentToken.hint(text), now, now + days.days)
      Audit.critical("agent_token.create", @actor, target(token), {access: access.name, days: days}) do |event|
        token.save!
        event.update_columns(target_id: token.id)
      end
      {token, text}
    end

    # Stops the token at once. Its owner may, and an administrator who manages the owner.
    def revoke(token : AgentToken) : Nil
      owner = User.find_by(id: token.user_id)
      allowed = @actor.id == token.user_id || (owner && @actor.role.manages?(owner.role_level))
      raise Forbidden.new("You may not revoke this") unless allowed
      Audit.critical("agent_token.revoke", @actor, target(token), {user_id: token.user_id}) do
        AgentToken.where(id: token.id!, revoked_at: nil).update_all(revoked_at: Azu::Clock.now)
      end
    end

    # The token with this *text* and the person it acts for, while both may.
    def self.find(text : String) : {AgentToken, User}?
      return unless Azu::Auth::AgentToken.shaped?(text, PREFIX)
      token = AgentToken.find_by(token_digest: Digests.of(text)) || return
      standing(token)
    end

    def self.standing(token : AgentToken) : {AgentToken, User}?
      return unless token.live?
      user = User.find_by(id: token.user_id) || return
      return if !user.enabled? || user.tokens_valid_from.try { |start| token.issued_at < start }
      {token, user}
    end

    def self.used(token : AgentToken) : Nil
      now = Azu::Clock.now
      return if token.last_used_at.try { |time| now - time < USED_EVERY }
      AgentToken.where(id: token.id!).update_all(last_used_at: now)
    end

    # Deletes the tokens that ended more than *older_than* ago.
    def self.prune(older_than : Time::Span = 90.days) : Int64
      limit = Azu::Clock.now - older_than
      AgentToken.where { expires_at < limit }.delete_all
    end

    private def target(token : AgentToken) : Audit::Target
      Audit::Target.new("agent_token", token.id, token.name)
    end
  end
end
