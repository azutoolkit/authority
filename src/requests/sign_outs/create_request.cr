module Authority
  struct SignOuts::CreateRequest
    include Azu::Request

    getter client_id : String?
    getter post_logout_redirect_uri : String?
    getter state : String?
  end
end
