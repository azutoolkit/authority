module Authority
  # Limits how often something may be tried, across every process.
  module Attempts
    class_property limiter : Authly::AttemptLimiter { OAuth::RedisAttemptLimiter.new }

    # Counts one attempt of *action* by *key* (an address, an account id) and raises `TooManyAttempts` past *limit* in
    # *window*. Without a key there is nobody to count.
    def self.count!(action : String, key : String?, limit : Int32, window : Time::Span) : Nil
      return if key.nil? || key.empty?
      raise TooManyAttempts.new(window) if limiter.increment("#{action}:#{key}", window) > limit
    end
  end
end
