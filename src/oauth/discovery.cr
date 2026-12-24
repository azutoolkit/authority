module Authority::OAuth
  # What this server can do, for applications to read (RFC 8414 and OpenID Connect Discovery). Authly's own document
  # also names endpoints and algorithms that are turned off here.
  module Discovery
    def self.document
      base = PublicAddress.to_s
      {
        issuer:                                base,
        authorization_endpoint:                "#{base}/oauth/authorize",
        token_endpoint:                        "#{base}/oauth/token",
        userinfo_endpoint:                     "#{base}/oauth/userinfo",
        end_session_endpoint:                  "#{base}/oauth/logout",
        jwks_uri:                              "#{base}/.well-known/jwks.json",
        revocation_endpoint:                   "#{base}/oauth/revoke",
        introspection_endpoint:                "#{base}/oauth/introspect",
        device_authorization_endpoint:         "#{base}/oauth/device/code",
        pushed_authorization_request_endpoint: "#{base}/oauth/par",
        scopes_supported:                      Scopes.names,
        response_types_supported:              ["code"],
        response_modes_supported:              ["query"],
        grant_types_supported:                 Clients::GRANT_TYPES.keys,
        subject_types_supported:               ["public"],
        id_token_signing_alg_values_supported: ["RS256"],
        token_endpoint_auth_methods_supported: ["client_secret_basic", "client_secret_post", "none"],
        code_challenge_methods_supported:      ["S256"],
        dpop_signing_alg_values_supported:     Authly.config.dpop_signing_algorithms,
        prompt_values_supported:               ["none", "login", "consent"],
        claims_supported:                      ["sub", "iss", "aud", "exp", "iat", "nonce", "name", "email", "email_verified", "picture", "updated_at"],
      }
    end
  end
end
