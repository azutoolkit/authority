module Authority
  # Sign-ins, kept on the server: the browser holds a random token, the database its digest, and ending the row ends the
  # session everywhere at once.
  module Sessions
    record Current, user : User, session : UserSession

    # How stale `last_seen_at` may get before a request writes it again.
    SEEN_EVERY = 1.minute

    # Starts a session and returns it with the token to give to the browser. The token is not kept.
    def self.start(user : User, methods : Array(String), ip : String? = nil, user_agent : String? = nil) : {UserSession, String}
      token = Digests.token
      now = Azu::Clock.now
      session = UserSession.new(user.id!, Digests.of(token), methods.join(' '), now, now, now + Settings.session_lifetime,
        Audit.clean(ip, 64), Audit.clean(user_agent))
      session.save!
      user.update_columns(last_signed_in_at: now)
      {session, token}
    end

    # The person *token* signs in, or nil when the session has ended or the account is disabled.
    def self.find(token : String) : Current?
      return if token.empty? || token.size > 100
      now = Azu::Clock.now
      session = UserSession.find_by(token_digest: Digests.of(token))
      return unless session && live?(session, now)
      user = User.find_by(id: session.user_id)
      return unless user && user.enabled?

      UserSession.where(id: session.id!).update_all(last_seen_at: now) if now - session.last_seen_at >= SEEN_EVERY
      Current.new(user, session)
    end

    def self.live?(session : UserSession, now : Time = Azu::Clock.now) : Bool
      session.revoked_at.nil? && session.expires_at > now && now - session.last_seen_at < Settings.session_idle_time
    end

    # The sessions somebody can still use.
    def self.live(now : Time = Azu::Clock.now)
      seen = now - Settings.session_idle_time
      UserSession.where(revoked_at: nil).where { (expires_at > now) & (last_seen_at > seen) }
    end

    def self.revoke(session : UserSession) : Nil
      UserSession.where(id: session.id!, revoked_at: nil).update_all(revoked_at: Azu::Clock.now)
    end

    # Ends every session of *user*, or all but *except*. Returns how many ended.
    def self.revoke_all(user : User, except : UserSession? = nil) : Int64
      sessions = UserSession.where(user_id: user.id!, revoked_at: nil)
      if kept = except.try(&.id)
        sessions = sessions.where.not(id: kept)
      end
      sessions.update_all(revoked_at: Azu::Clock.now)
    end

    # Deletes the sessions that ended more than *older_than* ago.
    def self.prune(older_than : Time::Span = 30.days) : Int64
      limit = Azu::Clock.now - older_than
      UserSession.where { expires_at < limit }.delete_all
    end
  end
end
