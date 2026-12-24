module Authority
  struct SignOuts::CreateEndpoint
    include Azu::Endpoint(SignOuts::CreateRequest, Azu::Response::Empty)
    include BrowserEndpoint

    post "/sign-out"

    def call : Azu::Response::Empty
      form = create_request
      SignIn.out(context)
      context.flash["notice"] = "You are signed out."
      back = SignOutRequest.new(form.client_id, form.post_logout_redirect_uri, form.state).back
      redirect to: back || "/sign-in", status: 303
    end
  end
end
