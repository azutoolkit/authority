module Authority
  # Confirms the address with the mailed token, or without one sends another link.
  struct Registrations::ConfirmEndpoint
    include Azu::Endpoint(Registrations::TokenRequest, Azu::Response::Empty)
    include BrowserEndpoint

    post "/verify-email"

    def call : Azu::Response::Empty
      form = token_request
      registrations = Registrations.new(context.actor)
      if form.token.empty?
        page = ReturnPath.append("/verify-email", form.return_to)
        or_back_to(page) { registrations.send_verification(signed_in!.user) }
        context.flash["notice"] = "We sent you another link."
        return redirect to: page, status: 303
      end

      or_back_to(context.signed_in ? "/verify-email" : "/sign-in") { registrations.verify_email(form.token) }
      context.flash["notice"] = "Your address is confirmed."
      redirect to: context.signed_in ? ReturnPath.safe(form.return_to) : "/sign-in", status: 303
    end
  end
end
