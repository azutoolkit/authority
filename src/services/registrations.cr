module Authority
  # What people do about their own account before they are signed in. The answers never tell whether an address has an
  # account: the mail does.
  class Registrations
    def initialize(@actor : Actor)
    end

    # Makes an account and sends the link that confirms its address.
    def sign_up(name : String, email : String, password : String) : Nil
      raise Forbidden.new("Accounts are made by an administrator here") unless Settings.sign_up?
      Attempts.count!("sign_up", @actor.ip, 20, 1.hour)
      if known = User.with_email(email)
        # The same checks as for a new address, or a weak password would tell the two apart
        Passwords.check(password, User.normalize_email(email), name)
        Passwords.digest(password) # and as much time
        UserMailer.new.already_registered(known).deliver_later if known.enabled? && mail_allowed?(known)
        return
      end
      send_verification(Accounts.new(@actor).create(email, name, password))
    end

    # Sends the link again.
    def send_verification(user : User) : Nil
      return if user.email_verified?
      Attempts.count!("verify_email", user.id, 5, 1.hour)
      UserMailer.new.verify_email(user, MailedLinks.issue(user, :verify_email)).deliver_later
    end

    def verify_email(token : String) : User
      user = MailedLinks.find(token, :verify_email)
      raise Invalid.new("token", "is no longer good: ask for a new link") unless user && MailedLinks.use(token, :verify_email)
      user.update_columns(email_verified_at: Azu::Clock.now, updated_at: Azu::Clock.now)
      Audit.record("user.verify_email", @actor, Audit::Target.user(user))
      user
    end

    # Sends a link to set a new password, when there is such an account.
    def forgot_password(email : String) : Nil
      Attempts.count!("forgot_password", @actor.ip, 20, 1.hour)
      user = User.with_email(email)
      return unless user && user.enabled? && mail_allowed?(user)
      UserMailer.new.reset_password(user, MailedLinks.issue(user, :reset_password)).deliver_later
      Audit.record("user.forgot_password", @actor, Audit::Target.user(user))
    end

    # Sets the password. Reading the mail also shows that the address is theirs. Until then somebody else may have made
    # the account, so what they connected to it goes.
    def reset_password(token : String, password : String) : User
      user = MailedLinks.find(token, :reset_password) || raise Invalid.new("link", "is no longer good: ask for a new one")
      Passwords.check(password, user.email, user.name)
      raise Invalid.new("link", "is no longer good: ask for a new one") unless MailedLinks.use(token, :reset_password)
      Accounts.new(Actor.user(user, @actor.ip, @actor.request_id)).set_password(user, password)
      take_over(user) unless user.email_verified?
      user
    end

    private def take_over(user : User) : Nil
      User.transaction do
        [Identity, Authenticator, RecoveryCode].each(&.where(user_id: user.id!).delete_all)
        user.update_columns(email_verified_at: Azu::Clock.now)
      end
    end

    # Nobody's mailbox can be filled from here. Past the limit the caller sees nothing of it.
    private def mail_allowed?(user : User) : Bool
      Attempts.count!("mail", user.id, 5, 1.hour)
      true
    rescue TooManyAttempts
      false
    end
  end
end
