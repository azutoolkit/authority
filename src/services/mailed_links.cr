module Authority
  # Links sent by mail that prove someone reads an address. Each works once and only for the address it was sent to.
  module MailedLinks
    enum Purpose
      VerifyEmail
      ResetPassword

      def name : String
        to_s.underscore
      end

      def lifetime : Time::Span
        verify_email? ? 1.day : 1.hour
      end
    end

    # A new token; one sent before for the same purpose stops working.
    def self.issue(user : User, purpose : Purpose, lifetime : Time::Span = purpose.lifetime) : String
      token = Digests.token
      AccountToken.transaction do
        AccountToken.where(user_id: user.id!, purpose: purpose.name).delete_all
        AccountToken.new(user.id!, purpose.name, Digests.of(token), user.email, Azu::Clock.now + lifetime).save!
      end
      token
    end

    # The account *token* was sent to, without using it up. nil when it is unknown, used, expired, or the address changed.
    def self.find(token : String, purpose : Purpose) : User?
      now = Azu::Clock.now
      row = AccountToken.where(token_digest: Digests.of(token), purpose: purpose.name, used_at: nil).where { expires_at > now }.first
      user = row.try { |link| User.find_by(id: link.user_id) } || return
      user if user.enabled? && user.email == row.try(&.email)
    end

    # Uses the token up. True for one caller only.
    def self.use(token : String, purpose : Purpose) : Bool
      now = Azu::Clock.now
      digest = Digests.of(token)
      Claim.won?(AuthorityDB.update.table(:account_tokens).set(used_at: now).where(token_digest: digest, purpose: purpose.name, used_at: nil)
        .where { account_tokens.expires_at > now })
    end
  end
end
