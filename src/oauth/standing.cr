module Authority::OAuth
  # Whether a signed token still counts. Its signature and expiry are Authly's to check; what a signature cannot tell is
  # that the person was disabled, changed their password or took their permission back.
  module Standing
    # The claim that marks a token an application got for itself.
    GRANT_CLAIM = "gty"

    # False for a token that must not be used any more. A text that is no token of ours is left to Authly to refuse.
    def self.good?(token : String) : Bool
      claims = Authly.jwt_decode(token).first.as_h
      client_id = claims["cid"]?.try(&.as_s?) || return false
      subject, issued_at = claims["sub"]?.try(&.as_s?), claims["iat"]?.try(&.as_i64?).try { |seconds| Time.unix(seconds) }
      return false unless subject && issued_at
      return false if DashboardAccess.asked?(WordList.parse(claims["scope"]?.try(&.as_s?).to_s)) &&
                      !DashboardAccess.stands?(subject, audience(claims["aud"]?), issued_at)
      if claims[GRANT_CLAIM]?.try(&.as_s?) == "client_credentials"
        return Client.enabled(client_id).try(&.honours?(issued_at)) || false
      end
      Consents.stands?(subject, client_id, issued_at)
    rescue JWT::Error
      true
    end

    private def self.audience(claim : JSON::Any?) : Array(String)
      return [] of String unless claim
      claim.as_a?.try(&.compact_map(&.as_s?)) || [claim.as_s?].compact
    end
  end
end
