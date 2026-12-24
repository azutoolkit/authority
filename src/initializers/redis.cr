module Authority
  # The one Redis pool of this process (REDIS_URL). It connects on first use.
  class_getter redis : Azu::Redis::Client { Azu::Redis.acquire(Azu::Redis::Config.from_env) }
end
