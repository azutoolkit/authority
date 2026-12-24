module Authority::OAuth
  # Spent and revoked tokens, in PostgreSQL: losing Redis must not bring a revoked token back. Tokens are signed
  # (JWT), so only what is no longer good is kept.
  class RevocationStore
    include Authly::TokenStore

    def store(token_id : String, payload)
    end

    def fetch(token_id : String)
      raise Authly::Error.invalid_token
    end

    def revoke(token_id : String) : Nil
      revoke(token_id, longest_life)
    end

    def revoke(token_id : String, ttl : Time::Span) : Nil
      insert(token_id, ttl)
    end

    def revoked?(token_id : String) : Bool
      guarded { TokenRevocation.where(token_digest: Digests.of(token_id)).exists? }
    end

    def valid?(token_id : String) : Bool
      !revoked?(token_id)
    end

    def consume(token_id : String) : Bool
      consume(token_id, longest_life)
    end

    # True for exactly one caller, however many ask at the same moment: the unique index decides.
    def consume(token_id : String, ttl : Time::Span) : Bool
      insert(token_id, ttl)
    end

    # Whether this call made the row.
    private def insert(token_id : String, ttl : Time::Span) : Bool
      now = Azu::Clock.now
      guarded do
        AuthorityDB.insert.into(:token_revocations)
          .values(id: CQL::ULIDCompat.generate, token_digest: Digests.of(token_id), expires_at: now + ttl, created_at: now, updated_at: now)
          .on_conflict(:token_digest).do_nothing.commit.rows_affected == 1
      end
    end

    # A row must outlive the token it names.
    private def longest_life : Time::Span
      Settings.refresh_lifetime + 1.day
    end

    private def guarded(&)
      yield
    rescue error : DB::Error | IO::Error
      Log.for("authority.oauth").error(exception: error) { "the revocation store does not answer" }
      raise Authly::StoreUnavailable.new("the revocation store does not answer")
    end
  end
end
