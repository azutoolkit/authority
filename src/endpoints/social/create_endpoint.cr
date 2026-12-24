module Authority
  # Sends a person to another provider: to sign in, or when they are signed in to connect it to their account.
  struct Social::CreateEndpoint
    include Azu::Endpoint(Social::CreateRequest, Azu::Response::Empty)
    include BrowserEndpoint

    post "/sign-in/with"

    def call : Azu::Response::Empty
      provider = create_request.provider
      raise NotFound.new("People cannot sign in with that here") unless SocialProviders.enabled.any?(&.name.==(provider))
      context.session.linking = context.signed_in.try(&.user.id)
      context.session.return_to = ReturnPath.safe(create_request.return_to)
      redirect to: "/oauth/social/#{provider}", status: 303
    end
  end
end
