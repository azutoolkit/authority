module Authority
  # Stands in front of Authly's handler. It keeps Authly's settings and keys current, lets public clients in, refuses
  # tokens that no longer stand, records what people allow, and shows errors as a page where a person reads them.
  class OAuthHandler
    include HTTP::Handler

    # Called by applications: no cookie is read, so any website may call them from a browser.
    MACHINE_PATHS = {"/oauth/token", "/oauth/par", "/oauth/device/code", "/oauth/introspect", "/oauth/revoke",
                     "/oauth/userinfo", "/.well-known/jwks.json"}
    DISCOVERY_PATHS = {"/.well-known/openid-configuration", "/.well-known/oauth-authorization-server"}
    SOCIAL_PATHS    = "/oauth/social/"
    MAX_BODY        = 64 * 1024
    # What a token that no longer stands is replaced with, so that Authly refuses it like any other unknown token
    NO_TOKEN = "revoked"

    def self.machine_path?(path : String) : Bool
      MACHINE_PATHS.includes?(path) || DISCOVERY_PATHS.includes?(path)
    end

    def initialize
      @authly = Authly::Handler.new
    end

    def call(context : HTTP::Server::Context)
      path = context.request.path
      if OAuthHandler.machine_path?(path)
        serve_application(context, path)
      elsif path == "/oauth/authorize"
        OAuth::Configuration.refresh
        authorize(context)
      elsif path.starts_with?(SOCIAL_PATHS)
        OAuth::Configuration.refresh
        social(context)
      else
        call_next(context)
      end
    end

    private def serve_application(context : HTTP::Server::Context, path : String) : Nil
      allow_other_origins(context)
      return context.response.status = :no_content if context.request.method == "OPTIONS"

      OAuth::Configuration.refresh
      return discovery(context) if DISCOVERY_PATHS.includes?(path)
      if context.request.method == "POST"
        limit_body(context.request)
        admit_public_client(context.request)
      end
      return if path == "/oauth/introspect" && !confidential_caller?(context)
      return if path == "/oauth/device/code" && !(device_client?(context) && dashboard_request?(context) && device_request_allowed?(context))
      drop_fallen_token(context.request, path)
      authly(context)
    end

    # A browser may read the answer, but sends no cookie along.
    private def allow_other_origins(context : HTTP::Server::Context) : Nil
      headers = context.response.headers
      headers["Access-Control-Allow-Origin"] = "*"
      headers["Access-Control-Allow-Methods"] = "GET, POST, OPTIONS"
      headers["Access-Control-Allow-Headers"] = "Authorization, Content-Type, DPoP"
      headers["Access-Control-Expose-Headers"] = "DPoP-Nonce, WWW-Authenticate"
      headers["Access-Control-Max-Age"] = "600"
      # These answers are read by other websites, which the default for pages forbids
      headers["Cross-Origin-Resource-Policy"] = "cross-origin"
    end

    private def discovery(context : HTTP::Server::Context) : Nil
      context.response.headers["Cache-Control"] = "public, max-age=300"
      json(context, :ok, OAuth::Discovery.document)
    end

    private def limit_body(request : HTTP::Request) : Nil
      request.body.try { |body| request.body = IO::Sized.new(body, MAX_BODY) }
    end

    # Authly wants a client id and a secret. A public client has only the id, so it is given an empty secret, which
    # `ClientDirectory` accepts for public clients alone.
    private def admit_public_client(request : HTTP::Request) : Nil
      return if request.headers.has_key?("Authorization")
      params = request.form_params
      id = params["client_id"]?
      return if id.nil? || params.has_key?("client_secret")
      params["client_secret"] = "" if Client.enabled(id).try(&.confidential?) == false
    end

    # Whoever may ask about any token must have a secret.
    private def confidential_caller?(context : HTTP::Server::Context) : Bool
      id, _ = Authly::ClientAuthentication.credentials(context)
      return true if id.nil? || Client.enabled(id).try(&.confidential?) != false
      json(context, :unauthorized, {error: "invalid_client", error_description: "A public client may not introspect tokens"})
      false
    end

    # Whether the application is registered for devices: Authly does not ask. An application without that could be used to
    # talk people out of their tokens, although it only ever sends them back to its own address. One that does not exist
    # is Authly's to refuse.
    private def device_client?(context : HTTP::Server::Context) : Bool
      client = Client.enabled(context.request.form_params["client_id"]?.to_s)
      return true if client.nil? || client.may_use?(Clients::DEVICE_GRANT)
      json(context, :bad_request, {error: "unauthorized_client", error_description: "The application is not registered for devices"})
      false
    end

    # Who asks to look at a dashboard names one deployment, holds a key, and asks for nothing else.
    private def dashboard_request?(context : HTTP::Server::Context) : Bool
      params = context.request.form_params
      scopes = WordList.parse(params["scope"]?.to_s)
      return true unless DashboardAccess.asked?(scopes)
      error, reason =
        if scopes != [DashboardAccess::OBSERVE]
          {"invalid_scope", "Ask for #{DashboardAccess::OBSERVE} alone"}
        elsif params.fetch_all("resource").size != 1
          {"invalid_target", "Name one deployment as the resource"}
        elsif !context.request.headers.has_key?("DPoP")
          {"invalid_dpop_proof", "The token is bound to a key: send a DPoP proof"}
        else
          return true
        end
      json(context, :bad_request, {error: error, error_description: reason})
      false
    end

    # A device proves nothing when it asks for a code, and each one is a row in the database.
    private def device_request_allowed?(context : HTTP::Server::Context) : Bool
      Attempts.count!("device.start", context.client_ip, 60, 10.minutes)
      true
    rescue error : TooManyAttempts
      context.response.headers["Retry-After"] = error.retry_after.total_seconds.to_i.to_s
      json(context, :too_many_requests, {error: "slow_down"})
      false
    end

    private def drop_fallen_token(request : HTTP::Request, path : String) : Nil
      case path
      when "/oauth/userinfo"
        scheme, _, token = request.headers["Authorization"]?.to_s.partition(' ')
        request.headers["Authorization"] = "#{scheme} #{NO_TOKEN}" unless token.empty? || OAuth::Standing.good?(token)
      when "/oauth/introspect" then drop_fallen_field(request, "token")
      when "/oauth/token"
        {"refresh_token", "subject_token", "actor_token"}.each { |field| drop_fallen_field(request, field) }
      end
    end

    private def drop_fallen_field(request : HTTP::Request, field : String) : Nil
      token = request.form_params[field]?.presence || return
      request.form_params[field] = NO_TOKEN unless OAuth::Standing.good?(token)
    end

    private def authorize(context : HTTP::Server::Context) : Nil
      case context.request.method
      when "GET"
        asked = OAuth::Asked.new(context)
        return if signed_in_again?(context, asked) || silent_refusal?(context, asked)
        as_page(context) { authly(context) }
      when "POST"
        limit_body(context.request)
        as_page(context) { decide(context) }
      else
        call_next(context)
      end
    end

    # `prompt=login`: the person signs in again, then comes back. Someone who is not signed in does so anyway.
    private def signed_in_again?(context : HTTP::Server::Context, asked : OAuth::Asked) : Bool
      return false unless asked.sign_in_again?
      asked.signed_in_enough
      return false unless context.signed_in
      Redirects.send(context, ReturnPath.append("/sign-in?again=true", context.request.resource))
      true
    end

    # `prompt=none`: the application asks without showing the person anything, so it gets an error, not a sign-in page.
    private def silent_refusal?(context : HTTP::Server::Context, asked : OAuth::Asked) : Bool
      return false unless asked.prompts.includes?("none")
      return false if context.signed_in.try(&.user.email_verified?)

      address = asked["redirect_uri"]
      client = Client.enabled(asked["client_id"])
      return false unless client && Redirects.match?(client.redirect_uri_list, address)
      Redirects.send(context, Redirects.with_params(address, {"error" => "login_required", "state" => asked["state"]}))
      true
    end

    # The answer to the consent page. What the person allowed is recorded before the code leaves this server.
    private def decide(context : HTTP::Server::Context) : Nil
      form = context.request.form_params
      claims = Authly::FormToken.verify(Authly::AuthorizationHandler::CONSENT, form["consent_token"]?.to_s)
      authly(context)
      return unless claims && form["decision"]? == "approve" && context.response.status_code < 400
      return if error_in?(context.response.headers["Location"]?)

      user = User.find_by(id: claims["subject"])
      client = Client.enabled(claims["client_id"])
      raise NotFound.new("The account or the application is gone") unless user && client
      Consents.grant(user, client, WordList.parse(claims["scope"]), context.actor)
    rescue error
      context.response.headers.delete("Location")
      raise error
    end

    # Whether the application is told that it gets nothing. The answer stands in the query or behind the #.
    private def error_in?(location : String?) : Bool
      uri = URI.parse(location || return false)
      [uri.query, uri.fragment].compact.any? { |text| URI::Params.parse(text).has_key?("error") }
    end

    # Signing in with another provider. Authly could also issue an application's code right here, without asking the
    # person and without PKCE, so a request that names a client is refused.
    private def social(context : HTTP::Server::Context) : Nil
      raise NotFound.new("There is no such page") if context.request.query_params.has_key?("client_id")
      return come_back(context) if context.request.method == "POST"
      SocialProviders.apply
      buffered(context) do |status, _|
        next if status < 400
        Log.for("authority.oauth").warn { "sign-in with #{context.request.path.lchop(SOCIAL_PATHS)} failed (#{status})" }
        SocialCallback.new(context).failed
      end
    end

    # Apple answers with a form sent from its own site, and browsers leave our cookie out of that. They include it when
    # the same answer arrives as an address.
    private def come_back(context : HTTP::Server::Context) : Nil
      limit_body(context.request)
      Redirects.send(context, "#{context.request.path}?#{context.request.form_params}", :see_other)
    end

    # Shows what Authly refuses as a page.
    private def as_page(context : HTTP::Server::Context, &run : ->) : Nil
      buffered(context, run) do |status, body|
        raise RequestRefused.new(status, body) if status >= 400
      end
    end

    # Runs Authly and gives the block the status and body before anything is sent; an answer above 399 is not sent.
    private def buffered(context : HTTP::Server::Context, run : -> = -> { authly(context) }, & : Int32, String ->) : Nil
      response = context.response
      output, response.output = response.output, IO::Memory.new
      body = response.output.as(IO::Memory)
      begin
        run.call
      ensure
        response.output = output
      end
      status = response.status_code
      yield status, body.to_s
      output.write(body.to_slice) if status < 400
    end

    private def authly(context : HTTP::Server::Context) : Nil
      @authly.next ||= @next
      @authly.call(context)
    end

    private def json(context : HTTP::Server::Context, status : HTTP::Status, body) : Nil
      context.response.status = status
      context.response.content_type = "application/json"
      body.to_json(context.response) unless context.request.method == "HEAD"
    end
  end

  # An application sent a person here with a request that cannot be answered. There is no address that could be trusted
  # with the error, so the person sees it.
  class RequestRefused < Azu::Response::Error
    def initialize(status : Int32, reason : String)
      super("This sign-in link does not work", HTTP::Status.new(status), [reason.presence || "The request is not valid"])
      self.detail = "The application sent a request this server cannot answer: #{reason.presence || "the request is not valid"}. Go back to it and try again, or tell its makers."
    end
  end
end
