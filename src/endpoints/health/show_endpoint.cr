module Authority::Health
  # The process answers. Nothing else is asked, so a slow database does not get the process killed.
  struct ShowEndpoint
    include Azu::Endpoint(NoInput, Azu::Response::Json(Status))

    get "/health"

    def call : Azu::Response::Json(Status)
      Azu::Response::Json.new(Status.new("ok"))
    end
  end
end
