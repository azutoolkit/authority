module Authority
  # Everything that changes an account, checked against who asks and written to the audit log.
  class Accounts
    # How long the link of an invitation works
    INVITATION = 7.days

    def initialize(@actor : Actor)
    end

    # Makes an account. *password* may be nil for someone who will set it from a mailed link or signs in elsewhere.
    def create(email : String, name : String, password : String? = nil, role : Role = Role::User,
               verified : Bool = false) : User
      raise Forbidden.new("You may not give the role #{role.name}") unless role.user? || @actor.role.manages?(role)

      user = User.new(User.normalize_email(email), name.strip)
      check_identity(user.email, user.name)
      if password
        Passwords.check(password, user.email, user.name)
        user.password_digest = Passwords.digest(password)
        user.password_changed_at = Azu::Clock.now
      end
      user.role = role.name
      user.email_verified_at = Azu::Clock.now if verified

      target = Audit::Target.new("user", nil, user.email)
      Audit.critical("user.create", @actor, target, {role: role.name}) do |event|
        insert(user)
        event.update_columns(target_id: user.id)
        user
      end
    end

    # Makes an account for someone and mails them a link to set their password. Using it also confirms the address.
    def invite(email : String, name : String, role : Role = Role::User) : User
      user = create(email, name, role: role)
      UserMailer.new.invitation(user, MailedLinks.issue(user, :reset_password, INVITATION)).deliver_later
      user
    end

    # Mails a link to set a new password, for someone who asks an administrator instead of the sign-in page.
    def send_password_link(user : User) : Nil
      manage!(user)
      raise Conflict.new("This account is disabled") unless user.enabled?
      UserMailer.new.reset_password(user, MailedLinks.issue(user, :reset_password)).deliver_later
      Audit.record("user.password_link", @actor, Audit::Target.user(user))
    end

    # Changes the name and the address. A new address has to be confirmed again; the old one is told about it.
    def update(user : User, name : String, email : String) : User
      manage!(user) unless own?(user)
      address, before = User.normalize_email(email), user.email
      check_identity(address, name.strip)
      return user if address == before && name.strip == user.name

      Audit.critical("user.update", @actor, Audit::Target.user(user), {email: address == before ? nil : address}) do
        user.name = name.strip
        user.email = address
        user.email_verified_at = nil unless address == before
        insert(user)
      end
      announce(user, before) unless address == before
      user
    end

    def change_role(user : User, role : Role) : User
      manage!(user)
      raise Forbidden.new("You may not give the role #{role.name}") unless @actor.role.manages?(role)
      raise Forbidden.new("You cannot change your own role") if own?(user)

      Audit.critical("user.role", @actor, Audit::Target.user(user), {from: user.role, to: role.name}) do
        guard_last_super_admin(user, still_one: role.super_admin?) do
          user.update_columns(role: role.name, updated_at: Azu::Clock.now)
        end
      end
      user
    end

    # Ends every session of the account and refuses its sign-ins until `enable`. The tokens applications hold for it stay
    # refused after that too.
    def disable(user : User) : User
      manage!(user)
      raise Forbidden.new("You cannot disable your own account") if own?(user)

      Audit.critical("user.disable", @actor, Audit::Target.user(user)) do
        guard_last_super_admin(user) do
          now = Azu::Clock.now
          user.update_columns(disabled_at: now, tokens_valid_from: now, updated_at: now)
          Sessions.revoke_all(user)
        end
      end
      user
    end

    def enable(user : User) : User
      manage!(user)
      Audit.critical("user.enable", @actor, Audit::Target.user(user)) do
        user.update_columns(disabled_at: nil, updated_at: Azu::Clock.now)
      end
      user
    end

    def unlock(user : User) : User
      manage!(user)
      user.update_columns(failed_sign_ins: 0, locked_until: nil)
      Audit.record("user.unlock", @actor, Audit::Target.user(user))
      user
    end

    # Sets a password, ends the account's other sessions and refuses the tokens applications hold for it: whoever knew
    # the old one is out.
    def set_password(user : User, password : String, keep : UserSession? = nil) : User
      manage!(user) unless own?(user)
      Passwords.check(password, user.email, user.name)

      Audit.critical("user.password", @actor, Audit::Target.user(user)) do
        User.transaction do
          now = Azu::Clock.now
          user.update_columns(password_digest: Passwords.digest(password), password_changed_at: now, tokens_valid_from: now,
            failed_sign_ins: 0, locked_until: nil, updated_at: now)
          Sessions.revoke_all(user, except: keep)
        end
      end
      user
    end

    def end_session(user : User, session : UserSession) : Nil
      manage!(user) unless own?(user)
      Audit.critical("session.revoke", @actor, Audit::Target.user(user), {session: session.id}) { Sessions.revoke(session) }
    end

    # Ends every session of the account, or all but *except*. Returns how many ended.
    def end_sessions(user : User, except : UserSession? = nil) : Int64
      manage!(user) unless own?(user)
      Audit.critical("session.revoke_all", @actor, Audit::Target.user(user)) { Sessions.revoke_all(user, except: except) }
    end

    # Takes away the sign-in with another provider, unless it is the only way into the account.
    def disconnect(user : User, identity : Identity) : Nil
      manage!(user) unless own?(user)
      if user.password_digest.nil? && Identity.where(user_id: user.id!).count == 1
        raise Conflict.new("This is the only way to sign in to the account: set a password first")
      end
      Audit.critical("identity.disconnect", @actor, Audit::Target.user(user), {provider: identity.provider}) { identity.delete! }
    end

    # Deletes the account and its sessions. The audit log keeps what the account did.
    def delete(user : User) : Nil
      manage!(user)
      raise Forbidden.new("You cannot delete your own account here") if own?(user)

      Audit.critical("user.delete", @actor, Audit::Target.user(user)) do
        guard_last_super_admin(user) { user.delete! }
      end
    end

    # Whoever reads the old address learns of it: a stolen session cannot take the account over unseen.
    private def announce(user : User, before : String) : Nil
      UserMailer.new.email_changed(user, before).deliver_later
      Registrations.new(@actor).send_verification(user)
    end

    private def own?(user : User) : Bool
      @actor.user? && @actor.id == user.id
    end

    private def manage!(user : User) : Nil
      raise Forbidden.new("You may not manage this account") unless @actor.role.manages?(user.role_level)
    end

    private def check_identity(email : String, name : String) : Nil
      errors = {} of String => Array(String)
      errors["email"] = ["is not an email address"] if email.size > 254 || !email.matches?(User::EMAIL)
      errors["name"] = ["must be 1 to 100 characters on one line"] if name.empty? || name.size > 100 || name.matches?(/\p{C}/)
      raise Invalid.new(errors) unless errors.empty?
    end

    private def insert(user : User) : Nil
      user.save!
    rescue CQL::RecordNotUnique
      raise Conflict.new("An account with this email already exists")
    end

    # Runs the block in a transaction that holds the enabled super admins, and refuses when *user* is the last one: two
    # super admins cannot remove each other at the same moment.
    private def guard_last_super_admin(user : User, still_one : Bool = false, &) : Nil
      User.transaction do
        holders = User.where(role: Role::SuperAdmin.name, disabled_at: nil).order_by(id: :asc).lock.all.map(&.id!)
        if !still_one && holders == [user.id!]
          raise Conflict.new("This is the last super admin: make another one first")
        end
        yield
      end
    end
  end
end
