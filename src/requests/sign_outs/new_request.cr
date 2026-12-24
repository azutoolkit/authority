module Authority
  # OpenID Connect RP-Initiated Logout.
  struct SignOuts::NewRequest
    include Azu::Request

    getter id_token_hint : String?
    getter client_id : String?
    getter post_logout_redirect_uri : String?
    getter state : String?
  end
end
