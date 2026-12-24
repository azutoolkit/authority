module Authority
  struct SecondFactors::CreateEndpoint
    include Azu::Endpoint(SecondFactors::CreateRequest, Azu::Response::Empty)
    include BrowserEndpoint

    post "/sign-in/code"

    def call : Azu::Response::Empty
      form = create_request
      path = or_back_to(ReturnPath.append("/sign-in/code", form.return_to)) do
        SignIn.new(context).with_code(form.code, form.return_to)
      end
      redirect to: path, status: 303
    end
  end
end
