module Authority::OAuth
  # What Authly keeps for minutes at most, in Redis. Every "use it once" and "count it" is one atomic command.
  module RedisBacked
    PREFIX = "authority:oauth:"

    private def key(kind : String, name : String) : String
      "#{PREFIX}#{kind}:#{Digests.of(name)}"
    end

    private def redis(operation : String, & : ::Redis -> T) : T forall T
      Authority.redis.run(operation) { |connection| yield connection }
    rescue error : ::Redis::Error | IO::Error
      Log.for("authority.oauth").error(exception: error) { "Redis does not answer (#{operation})" }
      raise Authly::StoreUnavailable.new("Redis does not answer")
    end

    private def seconds(span : Time::Span) : Int32
      {span.total_seconds.ceil.to_i, 1}.max
    end
  end

  class RedisStateStore
    include Authly::StateStore
    include RedisBacked

    def store(state : String, ttl : Time::Span = 5.minutes)
      redis("state.store", &.set(key("state", state), "1", ex: seconds(ttl)))
    end

    def valid?(state : String) : Bool
      redis("state.valid", &.exists(key("state", state))) == 1
    end

    def consume(state : String) : Bool
      redis("state.consume", &.del(key("state", state))) == 1
    end
  end

  class RedisPARStore
    include Authly::PARStore
    include RedisBacked

    record Entry, params : Hash(String, String), client_id : String, expires_at : Time, pushed_at : Time do
      include JSON::Serializable
    end

    def store(request_uri : String, params : Hash(String, String), client_id : String, ttl : Time::Span = 90.seconds)
      entry = Entry.new(params, client_id, Time.utc + ttl, Azu::Clock.now)
      redis("par.store", &.set(key("par", request_uri), entry.to_json, ex: seconds(ttl)))
    end

    def fetch(request_uri : String) : Authly::PARData?
      find(request_uri).try { |entry| Authly::PARData.new(entry.params, entry.client_id, entry.expires_at) }
    end

    # What was pushed, without using it up.
    def find(request_uri : String) : Entry?
      redis("par.fetch", &.get(key("par", request_uri))).try { |stored| Entry.from_json(stored) }
    end

    def valid?(request_uri : String) : Bool
      redis("par.valid", &.exists(key("par", request_uri))) == 1
    end

    def consume(request_uri : String) : Bool
      redis("par.consume", &.del(key("par", request_uri))) == 1
    end
  end

  # Counts attempts in a window that starts with the first one.
  class RedisAttemptLimiter
    include Authly::AttemptLimiter
    include RedisBacked

    # The count and its expiry in one step: a counter left without one would lock its key for good
    COUNT = <<-LUA
      local count = redis.call('INCR', KEYS[1])
      if count == 1 then redis.call('EXPIRE', KEYS[1], ARGV[1]) end
      return count
      LUA

    def exceeded?(key : String, limit : Int32) : Bool
      count = redis("attempts.read", &.get(key("attempts", key)))
      (count.try(&.to_i?) || 0) >= limit
    end

    def increment(key : String, window : Time::Span) : Int32
      name = key("attempts", key)
      redis("attempts.count", &.eval(COUNT, [name], [seconds(window).to_s])).as(Int64).to_i
    end
  end
end
