module Authority
  struct PasswordResets::UpdateEndpoint
    include Azu::Endpoint(PasswordResets::UpdateRequest, Azu::Response::Empty)
    include BrowserEndpoint

    post "/reset-password"

    def call : Azu::Response::Empty
      form = update_request
      or_back_to("/reset-password?#{URI::Params.encode({"token" => form.token})}") do
        Registrations.new(context.actor).reset_password(form.token, form.password)
      end
      context.flash["notice"] = "Your password is changed. Sign in with the new one."
      redirect to: "/sign-in", status: 303
    end
  end
end
