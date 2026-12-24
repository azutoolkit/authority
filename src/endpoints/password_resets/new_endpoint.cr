module Authority
  struct PasswordResets::NewEndpoint
    include Azu::Endpoint(NoInput, PasswordResets::NewPage)
    include BrowserEndpoint

    get "/forgot-password"

    def call : PasswordResets::NewPage
      PasswordResets::NewPage.new(filled_in("email"))
    end
  end
end
