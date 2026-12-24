module Authority::Health
  # Whether this instance can serve: a load balancer sends traffic on 200 only.
  struct ReadyEndpoint
    include Azu::Endpoint(NoInput, Azu::Response::Json(Status))

    get "/ready"

    def call : Azu::Response::Json(Status)
      checks = {
        "database" => answers? { Setting.count },
        "redis"    => answers? { Authority.redis.run("ping", &.ping) },
      }
      ready = checks.values.all?
      status(ready ? 200 : 503)
      Azu::Response::Json.new(Status.new(ready ? "ok" : "unavailable", checks))
    end

    private def answers?(&) : Bool
      yield
      true
    rescue error
      Log.for("authority.health").warn(exception: error) { "a readiness check failed" }
      false
    end
  end
end
