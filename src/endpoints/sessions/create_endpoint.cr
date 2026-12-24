module Authority
  struct Sessions::CreateEndpoint
    include Azu::Endpoint(Sessions::CreateRequest, Azu::Response::Empty)
    include BrowserEndpoint

    post "/sign-in"

    def call : Azu::Response::Empty
      form = create_request
      path = or_back_to(ReturnPath.append("/sign-in?again=true", form.return_to), {"email" => form.email}) do
        SignIn.new(context).with_password(form.email, form.password, form.return_to)
      end
      redirect to: path, status: 303
    end
  end
end
