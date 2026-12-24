module Authority
  # Turns what a service refuses into the answer for it. Pages with a form catch their own refusals; this is for the rest.
  class Refusals
    include HTTP::Handler

    def call(context : HTTP::Server::Context)
      call_next(context)
    rescue error : SentElsewhere
      Redirects.send(context, error.path, :see_other)
    rescue error : TooManyAttempts
      context.response.headers["Retry-After"] = error.retry_after.total_seconds.to_i.to_s
      raise answer("Too many attempts", :too_many_requests, error)
    rescue error : NotFound
      raise answer("Not found", :not_found, error)
    rescue error : Forbidden
      raise answer("Not allowed", :forbidden, error)
    rescue error : SignInRefused
      raise answer("Sign-in refused", :unauthorized, error)
    rescue error : Conflict
      raise answer("Not possible now", :conflict, error)
    rescue error : Refusal
      raise answer("Not accepted", :unprocessable_entity, error)
    end

    private def answer(title : String, status : HTTP::Status, refusal : Refusal) : Azu::Response::Error
      message = refusal.message || title
      Azu::Response::Error.new(title, status, [message], detail: message)
    end
  end
end
