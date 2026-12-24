module Authority::API
  # Stands before everything below `/api/v1`. Whoever is not signed in learns nothing about which paths exist, and every
  # error, down to one nobody expected, is answered as JSON. The handlers for pages and forms after it are left out: the
  # API has its own protection against forged requests (`CSRF_HEADER`).
  class Gate
    include HTTP::Handler
    include Azu::Auth::AuthenticationStage

    @chain : HTTP::Handler

    def initialize
      site = Azu::App.default.router
      serve = ->(context : HTTP::Server::Context) do
        authenticate(context)
        site.process(context)
        nil
      end
      @chain = HTTP::Server.build_middleware([Azu::Handler::Rescuer.new] of HTTP::Handler, serve)
    end

    def call(context : HTTP::Server::Context)
      path = context.request.path
      return call_next(context) unless path == PREFIX || path.starts_with?("#{PREFIX}/")
      Azu.with_config(API.app.config) { @chain.call(context) }
    end

    private def authenticate(context : HTTP::Server::Context) : Nil
      auth = API.app.config.auth
      context.principal = Caller.of(context) ||
                          raise Azu::Response::AuthenticationError.new(auth.unauthorized_message, code: auth.unauthorized_code)
    end
  end

  # What a service refuses becomes the answer for it, with the reason.
  class Answers
    include Azu::Router::Hook

    def call(context : HTTP::Server::Context, route : Azu::Router::Route) : Nil
    end

    def around(context : HTTP::Server::Context, route : Azu::Router::Route, &) : Nil
      yield
    rescue error : Refusal
      raise answer(error)
    end

    private def answer(error : Refusal) : Azu::Response::Error
      message = error.message || "Not possible"
      case error
      when Invalid         then Azu::Response::ValidationError.new(error.errors, message: message)
      when NotFound        then Azu::Response::NotFound.new(message: message)
      when Conflict        then Azu::Response::Conflict.new(message)
      when TooManyAttempts then Azu::Response::RateLimitError.new(error.retry_after.total_seconds.to_i, message: message)
      when SignInRefused   then Azu::Response::AuthorizationError.new(message, code: "password_required")
      else                      Azu::Response::AuthorizationError.new(message)
      end
    end
  end
end
