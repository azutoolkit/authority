module Authority
  # Checks an email and password. An attempt is counted before the password is looked at, so guesses sent at the same
  # moment cannot outrun the lock.
  class PasswordSignIn
    REFUSED = "The email or password is not right, or the account is locked for a while"

    def initialize(@actor : Actor)
    end

    # The account, or `SignInRefused` with the same words whatever was wrong.
    def call(email : String, password : String) : User
      user = User.with_email(email)
      allowed = user ? count_attempt(user) : false
      matched = Passwords.matches?(user.try(&.password_digest), password)

      if user && allowed && matched && user.enabled?
        User.where(id: user.id!).update_all(failed_sign_ins: 0, locked_until: nil)
        return user
      end
      refuse(user, email, reason(user, allowed, matched))
    end

    # Counts the attempt and locks the account at the threshold. False when it is locked already.
    private def count_attempt(user : User) : Bool
      User.transaction do
        row = User.where(id: user.id!).lock.first
        next false if row.nil? || row.locked?

        attempts = row.failed_sign_ins + 1
        if attempts >= Settings.lockout_threshold
          row.update_columns(failed_sign_ins: 0, locked_until: Azu::Clock.now + Settings.lockout_time)
        else
          row.update_columns(failed_sign_ins: attempts)
        end
        true
      end || false
    end

    # People type their password into the wrong field now and then: only an address goes to the log.
    private def named(email : String) : String
      email.matches?(User::EMAIL) ? email : "(not an address)"
    end

    private def reason(user : User?, allowed : Bool, matched : Bool) : String
      return "unknown_account" unless user
      return "locked" unless allowed
      matched ? "disabled" : "wrong_password"
    end

    private def refuse(user : User?, email : String, reason : String) : NoReturn
      target = user ? Audit::Target.user(user) : Audit::Target.new("user", nil, named(email))
      Audit.record("session.sign_in", @actor, target, "refused", {reason: reason})
      raise SignInRefused.new(REFUSED)
    end
  end
end
