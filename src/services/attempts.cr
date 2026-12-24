module Authority
  # Limits how often something may be tried, across every process.
  module Attempts
    class_property limiter : Authly::AttemptLimiter { OAuth::RedisAttemptLimiter.new }

    # Counts one attempt of *action* by *key* (an address, an account id) and raises `TooManyAttempts` past *limit* in
    # *window*. Without a key there is nobody to count.
    def self.count!(action : String, key : String?, limit : Int32, window : Time::Span) : Nil
      return if key.nil? || key.empty?
      raise TooManyAttempts.new(window) if limiter.increment("#{action}:#{counted_as(key)}", window) > limit
    end

    # One subscriber holds a whole IPv6 network and can change the rest at will, so the network counts.
    private def self.counted_as(key : String) : String
      address = Azu::Handler::ClientAddress.parse(key)
      address ? Azu::Handler::ClientAddress.key(address) : key
    end
  end
end
