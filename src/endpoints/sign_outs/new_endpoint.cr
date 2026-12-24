module Authority
  # Where applications send people to sign out. Someone whose ID token the application holds is signed out at once;
  # anyone else is asked, or any website could sign people out.
  struct SignOuts::NewEndpoint
    include Azu::Endpoint(SignOuts::NewRequest, SignOuts::NewPage)
    include BrowserEndpoint

    get "/oauth/logout"

    def call : SignOuts::NewPage
      asked = new_request
      request = SignOutRequest.new(asked.client_id, asked.post_logout_redirect_uri, asked.state, asked.id_token_hint)
      current = context.signed_in || go_to(request.back || "/sign-in")
      if request.subject == current.user.id
        SignIn.out(context)
        go_to(request.back || "/sign-in")
      end
      SignOuts::NewPage.new(current.user.email, request.client, asked.post_logout_redirect_uri, request.state)
    end
  end
end
