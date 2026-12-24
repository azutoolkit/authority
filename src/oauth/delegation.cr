module Authority::OAuth
  # Applications that act for people: which token they may trade for one of their own, and what such a token opens here.
  module Delegation
    # Someone's agent, as their token says.
    record Bearer, user : User, client : Client, access : AgentAccess

    # Whether an application may trade a person's token for one that lets it act for them. The person must have allowed
    # this application itself, and all of the scopes: that another application holds a token of theirs is not enough.
    def self.allowed?(request : Authly::MayActRequest) : Bool
      return false unless request.actor == request.client_id
      client = Client.enabled(request.client_id)
      return false unless client && client.confidential? && client.may_use?(Clients::TOKEN_EXCHANGE)
      consent = Consent.find_by(user_id: request.subject, client_id: request.client_id, revoked_at: nil) || return false
      (request.scopes - consent.scope_list).empty? && (request.scopes - client.scope_list).empty?
    end

    # Who *token*, an access token of ours, lets act on this server and for whom. Only the scopes of `AgentAccess` open
    # it. A token bound to a key counts only with a proof of that key, which is not taken here.
    def self.bearer(token : String) : Bearer?
      Configuration.refresh
      claims = Authly::TokenManager.instance.active_claims(token) || return
      return if claims.has_key?("cnf")
      access = AgentAccess.of(WordList.parse(claims["scope"]?.try(&.as_s?) || "")) || return
      subject, client_id = claims["sub"]?.try(&.as_s?), claims["cid"]?.try(&.as_s?)
      issued_at = claims["iat"]?.try(&.as_i64?)
      standing(subject, client_id, access, Time.unix(issued_at)) if subject && client_id && issued_at
    end

    # The same for a call the application made before and a person has allowed since: it must still stand now.
    def self.standing(user_id : String, client_id : String, access : AgentAccess, issued_at : Time = Azu::Clock.now) : Bearer?
      return unless Consents.stands?(user_id, client_id, issued_at)
      user, client = User.find_by(id: user_id), Client.enabled(client_id)
      Bearer.new(user, client, access) if user && client
    end
  end
end
