module Authority
  # A person came back from another provider, which says who they are there. That account signs in here only when it
  # was connected before, or makes a new account. It never joins an existing one because the addresses match: the
  # provider may not have checked the address.
  class SocialCallback
    def initialize(@context : HTTP::Server::Context)
    end

    def call(profile : Authly::SocialProfile) : Nil
      browser = @context.session
      linking, return_to = browser.linking, browser.return_to
      browser.linking = browser.return_to = nil
      path = linking ? connect(profile, linking) : sign_in(profile, return_to)
      Redirects.send(@context, path)
    rescue error : Refusal
      @context.flash["error"] = error.message || "This sign-in did not work"
      Redirects.send(@context, ReturnPath.append(linking ? "/" : "/sign-in", return_to))
    end

    # The provider refused, or the answer was not the one asked for in this browser.
    def failed : Nil
      browser = @context.session
      page = browser.linking ? "/" : "/sign-in"
      return_to = browser.return_to
      browser.linking = browser.return_to = nil
      @context.flash["error"] = "Signing in with the other provider did not work. Try again."
      @context.response.content_type = "text/plain"
      Redirects.send(@context, ReturnPath.append(page, return_to))
    end

    private def sign_in(profile : Authly::SocialProfile, return_to : String?) : String
      user = known(profile) || register(profile)
      raise SignInRefused.new("This account is disabled") unless user.enabled?
      Identity.where(provider: profile.provider, uid: profile.uid).update_all(last_used_at: Azu::Clock.now)
      SignIn.new(@context).proved(user, ["fed"], return_to)
    end

    private def connect(profile : Authly::SocialProfile, user_id : String) : String
      user = @context.signed_in.try(&.user)
      raise SignInRefused.new("Sign in again to connect another provider") unless user && user.id == user_id
      if owner = known(profile)
        raise Conflict.new("That #{label(profile)} account is connected to another account here") unless owner.id == user_id
      else
        attach(user, profile)
      end
      @context.flash["notice"] = "You can now sign in with #{label(profile)}."
      "/"
    end

    private def known(profile : Authly::SocialProfile) : User?
      Identity.find_by(provider: profile.provider, uid: profile.uid).try { |identity| User.find_by(id: identity.user_id) }
    end

    private def register(profile : Authly::SocialProfile) : User
      email = profile.email.presence
      if email && User.with_email(email)
        raise Conflict.new("There is an account for #{email}. Sign in with your password, then connect #{label(profile)} to it.")
      end
      raise Forbidden.new("No account here is connected to that #{label(profile)} account") unless Settings.social_sign_up?
      raise Conflict.new("#{label(profile)} did not share an email address, which an account here needs") unless email
      # Or anybody could wait here with the address of somebody who has not come yet
      raise Conflict.new("#{label(profile)} does not say that #{email} is yours. Make an account with a password, then connect #{label(profile)} to it.") unless profile.email_verified?

      name = profile.name.presence || profile.nickname.presence || email.partition('@').first
      user = Accounts.new(@context.actor).create(email, name[0, 100], verified: true)
      attach(user, profile)
      user
    end

    private def attach(user : User, profile : Authly::SocialProfile) : Nil
      identity = Identity.new(user.id!, profile.provider, profile.uid, profile.email)
      Audit.critical("identity.connect", @context.actor, Audit::Target.user(user), {provider: profile.provider}) { identity.save! }
    rescue CQL::RecordNotUnique
      raise Conflict.new("A #{label(profile)} account is connected already")
    end

    private def label(profile : Authly::SocialProfile) : String
      SocialProviders::NAMES[profile.provider]? || profile.provider
    end
  end
end
