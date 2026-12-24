module Authority::OAuth
  # Asks a signed-in person whether an application may act for them, once: what they allowed before is remembered.
  module ConsentPrompt
    def self.call(context : HTTP::Server::Context, request : Authly::AuthorizationRequest, subject : String, token : String) : Nil
      client = Client.enabled(request.client_id) || raise NotFound.new("There is no such application")
      user = User.find_by(id: subject) || raise NotFound.new("There is no such account")
      scopes = request.scope.split(' ', remove_empty: true)
      prompts = context.request.query_params["prompt"]?.to_s.split(' ')

      if !prompts.includes?("consent") && remembered?(user, client, scopes, request)
        answer(context, request, {"code" => code(request, subject), "state" => request.state})
      elsif prompts.includes?("none")
        answer(context, request, {"error" => "consent_required", "state" => request.state})
      else
        page = Authority::Consents::NewPage.new(client, user, Scopes.describe(scopes), token, URI.parse(request.redirect_uri).host)
        context.response.content_type = "text/html; charset=utf-8"
        context.response.print page.render_html
      end
    end

    # Sends the browser back to the application. Its address was checked against the registered ones.
    def self.answer(context : HTTP::Server::Context, request : Authly::AuthorizationRequest, params : Hash(String, String)) : Nil
      Redirects.send(context, Redirects.with_params(request.redirect_uri, params))
    end

    # Not for an app on the person's own machine: any program there can pretend to be it (RFC 8252, section 8.6).
    private def self.remembered?(user : User, client : Client, scopes : Array(String), request : Authly::AuthorizationRequest) : Bool
      return false unless request.response_mode.in?("", "query")
      return false unless client.confidential? || request.redirect_uri.starts_with?("https://")
      consent = Consent.find_by(user_id: user.id!, client_id: client.id!, revoked_at: nil)
      !consent.nil? && (scopes - consent.scope_list).empty?
    end

    private def self.code(request : Authly::AuthorizationRequest, subject : String) : String
      Authly.code(request.response_type, request.client_id, request.redirect_uri, request.scope, request.code_challenge,
        request.challenge_method, subject, request.nonce, request.resource, request.dpop_jkt).to_s
    end
  end
end
