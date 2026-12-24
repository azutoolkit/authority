module Authority
  # Which applications a person allowed to act for them, and with that, which tokens still count.
  module Consents
    # Records that *user* allows *client* to have *scopes*, on top of what they allowed before.
    def self.grant(user : User, client : Client, scopes : Array(String), actor : Actor) : Consent
      consent = Consent.transaction { upsert(user, client, scopes) } || raise CQL::Error.new("the consent could not be saved")
      Audit.record("consent.grant", actor, Audit::Target.new("client", client.id, client.name), detail: {scopes: scopes})
      consent
    end

    # Takes the permission back: the application's tokens for this person stop working here at once.
    def self.revoke(consent : Consent, actor : Actor) : Nil
      raise Forbidden.new("You may not revoke this") unless actor.id == consent.user_id || actor.role >= Role::Admin
      client = Client.find_by(id: consent.client_id)
      Audit.critical("consent.revoke", actor, Audit::Target.new("client", consent.client_id, client.try(&.name)), {user_id: consent.user_id}) do
        Consent.where(id: consent.id!, revoked_at: nil).update_all(revoked_at: Azu::Clock.now)
      end
    end

    def self.of(user : User) : Array(Consent)
      Consent.where(user_id: user.id!, revoked_at: nil).order_by(granted_at: :desc).all
    end

    # Whether a token issued at *issued_at* to *client_id* for *user_id* still counts: the account and the application
    # are enabled, the person's password has not changed since, and what they allowed still stands.
    def self.stands?(user_id : String, client_id : String, issued_at : Time) : Bool
      user = User.find_by(id: user_id)
      return false if user.nil? || !user.enabled? || before?(issued_at, user.tokens_valid_from)
      consent = Consent.find_by(user_id: user_id, client_id: client_id, revoked_at: nil)
      return false if consent.nil? || before?(issued_at, consent.granted_at)
      Client.enabled(client_id).try(&.honours?(issued_at)) || false
    end

    # Tokens carry whole seconds.
    private def self.before?(issued_at : Time, moment : Time?) : Bool
      moment ? issued_at.to_unix < moment.to_unix : false
    end

    private def self.upsert(user : User, client : Client, scopes : Array(String)) : Consent
      now = Azu::Clock.now
      fresh = Consent.new(user.id!, client.id!, WordList.join(scopes), now)
      # One insert decides who made the row; the lock then lets the scopes be added to
      AuthorityDB.insert.into(:consents)
        .values(id: CQL::ULIDCompat.generate, user_id: fresh.user_id, client_id: fresh.client_id, scopes: "", granted_at: now, created_at: now, updated_at: now)
        .on_conflict(:user_id, :client_id).do_nothing.commit
      consent = Consent.where(user_id: fresh.user_id, client_id: fresh.client_id).lock.first!
      before = consent.revoked_at ? [] of String : consent.scope_list
      consent.scopes = WordList.join(before + scopes)
      consent.granted_at = now if consent.revoked_at
      consent.revoked_at = nil
      consent.save!
      consent
    end
  end
end
