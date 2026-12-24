module Authority
  struct SecondFactors::NewEndpoint
    include Azu::Endpoint(SecondFactors::NewRequest, SecondFactors::NewPage)
    include BrowserEndpoint

    get "/sign-in/code"

    def call : SecondFactors::NewPage
      return_to = ReturnPath.safe(new_request.return_to)
      user = SignIn.new(context).waiting || go_to(ReturnPath.append("/sign-in", return_to))
      SecondFactors::NewPage.new(user.email, return_to)
    end
  end
end
