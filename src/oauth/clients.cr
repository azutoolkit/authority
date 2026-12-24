module Authority::OAuth
  # Answers what Authly asks about applications from the `clients` table.
  class ClientDirectory
    include Authly::AuthorizableClient

    def valid_client?(client_id : String) : Bool
      !Client.enabled(client_id).nil?
    end

    def valid_redirect?(client_id : String, redirect_uri : String) : Bool
      Client.enabled(client_id).try { |client| Redirects.match?(client.redirect_uri_list, redirect_uri) } || false
    end

    # A public client proves nothing, so it may only come without a secret: PKCE ties the code to who asked for it.
    def authorized?(client_id : String, client_secret : String) : Bool
      client = Client.enabled(client_id) || return false
      return client_secret.empty? unless client.confidential?
      Digests.matches?(client.secret_digest, client_secret) || previous_secret?(client, client_secret)
    end

    def allowed_scopes?(client_id : String, scopes : String) : Bool
      client = Client.enabled(client_id) || return false
      asked = scopes.split(' ', remove_empty: true)
      !asked.empty? && (asked - client.scope_list).empty?
    end

    def allowed_grant_type?(client_id : String, grant_type : String) : Bool
      Client.enabled(client_id).try(&.grant_type_list.includes?(grant_type)) || false
    end

    # What the device endpoint asks with: `any? { |client| client.id == id }`.
    def any?(& : Client -> Bool) : Bool
      Client.where(disabled_at: nil).all.any? { |client| yield client }
    end

    private def previous_secret?(client : Client, secret : String) : Bool
      expires_at = client.previous_secret_expires_at
      return false unless expires_at && expires_at > Azu::Clock.now
      Digests.matches?(client.previous_secret_digest, secret)
    end
  end
end
