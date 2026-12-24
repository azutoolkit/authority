module Authority
  # An application that wants a person signed out here, and to have them back afterwards.
  struct SignOutRequest
    getter client : Client?
    getter state : String
    # The account the application's ID token names
    getter subject : String?

    def initialize(client_id : String?, @address : String?, state : String?, id_token : String? = nil)
      claims = id_token.presence.try { |token| SignOutRequest.claims(token) }
      @subject = claims.try(&.["sub"]?).try(&.as_s?)
      named = claims.try(&.["aud"]?).try(&.as_s?)
      # An ID token of another application than the one that asks proves nothing
      @subject = nil if named && client_id.presence && named != client_id
      @client = (client_id.presence || named).try { |id| Client.enabled(id) }
      @state = state || ""
    end

    # Where the person goes afterwards: only to an address the application registered for that.
    def back : String?
      address = @address.presence
      registered = client.try(&.post_logout_redirect_uri_list)
      return unless address && registered && Redirects.match?(registered, address)
      Redirects.with_params(address, {"state" => state})
    end

    # The claims of an ID token this server signed. An access or refresh token, which says what it is, does not do. It has usually expired by the time someone signs out.
    protected def self.claims(token : String) : Hash(String, JSON::Any)?
      payload, _ = JWT.decode(token, JWT::Algorithm::RS256, validate: false) do |header, _|
        SigningKeys.ring.public_pems[header["kid"]?.try(&.as_s?) || ""]? || raise JWT::DecodeError.new("unknown key")
      end
      payload.as_h?.try { |claims| claims unless claims.has_key?("token_type") }
    rescue JWT::Error
      nil
    end
  end
end
