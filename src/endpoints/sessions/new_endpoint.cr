module Authority
  struct Sessions::NewEndpoint
    include Azu::Endpoint(Sessions::NewRequest, Sessions::NewPage)
    include BrowserEndpoint

    get "/sign-in"

    def call : Sessions::NewPage
      return_to = ReturnPath.safe(new_request.return_to)
      go_to(return_to) if context.signed_in && !new_request.again?
      Sessions::NewPage.new(filled_in("email"), return_to, SocialProviders.buttons, Settings.sign_up?)
    end
  end
end
