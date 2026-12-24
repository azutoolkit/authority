module Authority::OAuth
  # What an application asks for when it sends someone here: in the address, or pushed before (RFC 9126). What was pushed
  # counts, whatever the address says.
  struct Asked
    getter prompts = [] of String

    @query : URI::Params
    @pushed : RedisPARStore::Entry?

    def initialize(@context : HTTP::Server::Context)
      @query = @context.request.query_params
      @pushed = @query["request_uri"]?.presence.try { |uri| RedisPARStore.new.find(uri) }
      @prompts = self["prompt"].split(' ', remove_empty: true)
      signed_in_enough if signed_in_since_pushed?
      write
    end

    def [](name : String) : String
      pushed = @pushed
      (pushed ? pushed.params[name]? : @query[name]?) || ""
    end

    def sign_in_again? : Bool
      prompts.includes?("login")
    end

    # Takes `login` out, so that it is asked for once.
    def signed_in_enough : Nil
      @prompts.delete("login")
      write
    end

    # A pushed request keeps saying `login`, also when the person comes back from doing so.
    private def signed_in_since_pushed? : Bool
      pushed, current = @pushed, @context.signed_in
      return false unless pushed && current
      current.session.authenticated_at >= pushed.pushed_at
    end

    # The rest of the request reads it from the address.
    private def write : Nil
      prompts.empty? ? @query.delete_all("prompt") : (@query["prompt"] = prompts.join(' '))
    end
  end
end
