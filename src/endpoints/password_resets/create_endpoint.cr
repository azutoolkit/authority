module Authority
  struct PasswordResets::CreateEndpoint
    include Azu::Endpoint(PasswordResets::CreateRequest, Azu::Response::Empty)
    include BrowserEndpoint

    post "/forgot-password"

    def call : Azu::Response::Empty
      or_back_to("/forgot-password", {"email" => create_request.email}) do
        Registrations.new(context.actor).forgot_password(create_request.email)
      end
      # The same words whether there is an account or not
      context.flash["notice"] = "If that address has an account, a link to set a new password is on its way."
      redirect to: "/sign-in", status: 303
    end
  end
end
