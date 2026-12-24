module Authority
  struct PasswordResets::EditEndpoint
    include Azu::Endpoint(PasswordResets::EditRequest, PasswordResets::EditPage)
    include BrowserEndpoint

    get "/reset-password"

    def call : PasswordResets::EditPage
      token = edit_request.token
      unless user = MailedLinks.find(token, :reset_password)
        context.flash["error"] = "That link is no longer good: ask for a new one."
        go_to("/forgot-password")
      end
      # The address holds the token: no other site may learn it
      header "Referrer-Policy", "no-referrer"
      PasswordResets::EditPage.new(user.email, token)
    end
  end
end
