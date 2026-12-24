module Authority
  struct Registrations::NewEndpoint
    include Azu::Endpoint(Registrations::NewRequest, Registrations::NewPage)
    include BrowserEndpoint

    get "/sign-up"

    def call : Registrations::NewPage
      raise NotFound.new("Accounts are made by an administrator here") unless Settings.sign_up?
      Registrations::NewPage.new(filled_in("name"), filled_in("email"), ReturnPath.safe(new_request.return_to))
    end
  end
end
