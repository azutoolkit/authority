module Authority
  struct Registrations::VerifyEndpoint
    include Azu::Endpoint(Registrations::TokenRequest, Registrations::VerifyPage)
    include BrowserEndpoint

    get "/verify-email"

    def call : Registrations::VerifyPage
      return_to = ReturnPath.safe(token_request.return_to)
      user = context.signed_in.try(&.user)
      if token_request.token.empty?
        user ||= signed_in!.user
        go_to(return_to) if user.email_verified?
      end
      header "Referrer-Policy", "no-referrer"
      Registrations::VerifyPage.new(user.try(&.email), token_request.token, return_to)
    end
  end
end
