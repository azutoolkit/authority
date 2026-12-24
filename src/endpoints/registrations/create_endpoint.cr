module Authority
  struct Registrations::CreateEndpoint
    include Azu::Endpoint(Registrations::CreateRequest, Azu::Response::Empty)
    include BrowserEndpoint

    post "/sign-up"

    def call : Azu::Response::Empty
      form = create_request
      or_back_to(ReturnPath.append("/sign-up", form.return_to), {"name" => form.name, "email" => form.email}) do
        Registrations.new(context.actor).sign_up(form.name, form.email, form.password)
      end
      context.flash["notice"] = "Check your mail: we sent you a link to finish."
      redirect to: ReturnPath.append("/sign-in", form.return_to), status: 303
    end
  end
end
