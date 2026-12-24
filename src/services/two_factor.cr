module Authority
  # The second step of a sign-in: a code from an authenticator app, or one of the recovery codes kept for the day the
  # app is gone. The secret is always made here, never taken from the browser.
  class TwoFactor
    RECOVERY_CODES = 10
    # Ten random bytes each, so a plain digest keeps them
    RECOVERY_BYTES = 10
    # Guesses an account gets in `WINDOW`
    ATTEMPTS = 10
    WINDOW   = 15.minutes

    # What an authenticator app needs. Shown once.
    record Enrolment, secret : String, uri : String

    def self.enabled?(user : User) : Bool
      Authenticator.where(user_id: user.id!).where.not(confirmed_at: nil).exists?
    end

    # Whether this server asks it of *user*.
    def self.required?(user : User) : Bool
      user.role_level.console? && Settings.two_factor_console?
    end

    def initialize(@user : User, @actor : Actor)
    end

    # Starts over with a new secret. It asks for nothing at sign-in until `confirm`.
    def start : Enrolment
      raise Conflict.new("Two-factor authentication is on already: turn it off first") if TwoFactor.enabled?(@user)
      secret = Totp.generate_secret
      Authenticator.transaction do
        Authenticator.where(user_id: @user.id!).delete_all
        Authenticator.new(@user.id!, SecretBox.seal(secret, purpose)).save!
      end
      Enrolment.new(secret, Totp.uri("Authority", @user.email, secret))
    end

    # Turns it on, given a code that shows the app works. Returns the recovery codes, which are not kept.
    def confirm(code : String) : Array(String)
      limit!
      row = Authenticator.find_by(user_id: @user.id!, confirmed_at: nil) || raise Conflict.new("Start with a new secret first")
      raise Invalid.new("code", "is not right") unless app_code?(row, code)

      codes = [] of String
      Audit.critical("mfa.enable", @actor, Audit::Target.user(@user)) do
        Authenticator.transaction do
          row.update_columns(confirmed_at: Azu::Clock.now)
          codes = replace_recovery_codes
        end
      end
      codes
    end

    # Checks a code at sign-in. Returns how it was proved, or raises `SignInRefused`.
    def verify(code : String) : String
      limit!
      row = Authenticator.where(user_id: @user.id!).where.not(confirmed_at: nil).first
      return "otp" if row && app_code?(row, code)
      return "recovery" if row && recovery_code?(code)
      Audit.record("mfa.verify", @actor, Audit::Target.user(@user), "refused")
      raise SignInRefused.new("The code is not right, or was used before")
    end

    # New recovery codes; the old ones stop working.
    def renew_recovery_codes : Array(String)
      raise Conflict.new("Two-factor authentication is off") unless TwoFactor.enabled?(@user)
      codes = [] of String
      Audit.critical("mfa.recovery_codes", @actor, Audit::Target.user(@user)) do
        RecoveryCode.transaction { codes = replace_recovery_codes }
      end
      codes
    end

    # Turns it off: the person themselves, or an administrator above them when the app and the codes are lost.
    def disable : Nil
      own = @actor.user? && @actor.id == @user.id
      raise Forbidden.new("You may not manage this account") unless own || @actor.role.manages?(@user.role_level)
      Audit.critical("mfa.disable", @actor, Audit::Target.user(@user)) do
        Authenticator.transaction do
          Authenticator.where(user_id: @user.id!).delete_all
          RecoveryCode.where(user_id: @user.id!).delete_all
        end
      end
    end

    def recovery_codes_left : Int64
      RecoveryCode.where(user_id: @user.id!, used_at: nil).count.to_i64
    end

    private def limit! : Nil
      Attempts.count!("mfa", @user.id, ATTEMPTS, WINDOW)
    end

    # A code works once: whoever moves `last_step` past it first has used it.
    private def app_code?(row : Authenticator, code : String) : Bool
      step = Totp.match(SecretBox.open(row.sealed_secret, purpose), code.gsub(/\s/, "")) || return false
      Claim.won?(AuthorityDB.update.table(:authenticators).set(last_step: step)
        .where { (authenticators.id == row.id!) & (authenticators.last_step < step) })
    end

    private def recovery_code?(code : String) : Bool
      used = Claim.won?(AuthorityDB.update.table(:recovery_codes).set(used_at: Azu::Clock.now)
        .where(user_id: @user.id!, code_digest: digest(code), used_at: nil))
      Audit.record("mfa.recovery_code_used", @actor, Audit::Target.user(@user)) if used
      used
    end

    private def replace_recovery_codes : Array(String)
      RecoveryCode.where(user_id: @user.id!).delete_all
      Array.new(RECOVERY_CODES) do
        text = Base32.encode(Random::Secure.random_bytes(RECOVERY_BYTES)).downcase
        RecoveryCode.new(@user.id!, digest(text)).save!
        text.scan(/.{4}/).map(&.[0]).join('-')
      end
    end

    private def digest(code : String) : String
      Digests.of(code.downcase.gsub(/[^a-z2-7]/, ""))
    end

    private def purpose : String
      "authenticator:#{@user.id}"
    end
  end
end
