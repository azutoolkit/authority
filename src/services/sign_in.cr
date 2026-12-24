module Authority
  # Takes a person from the first proof of who they are to a session, for one browser.
  class SignIn
    # How long someone may take to find their authenticator app
    CODE_WITHIN = 10.minutes

    def initialize(@context : HTTP::Server::Context)
    end

    # Checks an email and password. Returns the path to go to.
    def with_password(email : String, password : String, return_to : String?) : String
      Attempts.count!("sign_in", @context.client_ip, 100, 10.minutes)
      user = PasswordSignIn.new(visitor).call(email, password)
      proved(user, ["pwd"], return_to)
    end

    # The person proved who they are in *methods*. Someone with an authenticator app still owes a code, however they came.
    def proved(user : User, methods : Array(String), return_to : String?) : String
      unless TwoFactor.enabled?(user)
        return finish(user, methods, return_to)
      end
      browser.pending = Browser::PendingSignIn.new(user.id!, methods, Azu::Clock.now + CODE_WITHIN)
      ReturnPath.append("/sign-in/code", return_to)
    end

    # The account that owes a code here.
    def waiting : User?
      browser.pending_sign_in.try { |pending| User.find_by(id: pending.user_id, disabled_at: nil) }
    end

    def with_code(code : String, return_to : String?) : String
      user, pending = waiting, browser.pending_sign_in
      raise SignInRefused.new("That took too long: sign in again") unless user && pending
      method = TwoFactor.new(user, Actor.user(user, @context.client_ip, Azu::RequestContext.current_id)).verify(code)
      finish(user, pending.methods + [method, "mfa"], return_to)
    end

    # Ends the session here. The cookie starts over, so nothing of the person is left in the browser.
    def self.out(context : HTTP::Server::Context) : Nil
      if current = context.signed_in
        actor = context.actor
        Sessions.revoke(current.session)
        Audit.record("session.sign_out", actor, Audit::Target.user(current.user))
      end
      Session.session.delete
      context.forget_signed_in
    end

    private def finish(user : User, methods : Array(String), return_to : String?) : String
      @context.signed_in.try { |current| Sessions.revoke(current.session) }
      _, token = Sessions.start(user, methods, @context.client_ip, @context.request.headers["User-Agent"]?)
      # A new cookie id and CSRF token, so that one planted before the sign-in is worth nothing after it
      Session.session.authenticate do |session|
        session.token = token
        session.pending = nil
        session.csrf = nil
        session.linking = nil
        session.return_to = nil
      end
      @context.forget_signed_in
      Audit.record("session.sign_in", @context.actor, Audit::Target.user(user), detail: {methods: methods})
      ReturnPath.safe(return_to)
    end

    private def visitor : Actor
      Actor.visitor(@context.client_ip, Azu::RequestContext.current_id)
    end

    private def browser : Browser
      @context.session
    end
  end
end
