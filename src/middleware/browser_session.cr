require "session"
require "session/azu"

module Authority
  # What this server remembers about a browser, in an encrypted cookie. The sign-in itself is a row in the database
  # (`Sessions`); the cookie holds only the token that names it.
  class Browser < Session::Base
    # Someone who gave the right password (or came from another provider) and still owes a code.
    struct PendingSignIn
      include JSON::Serializable

      getter user_id : String
      getter methods : Array(String)
      getter expires_at : Time

      def initialize(@user_id : String, @methods : Array(String), @expires_at : Time)
      end
    end

    # The token of the sign-in, see `Sessions.find`
    property token : String?
    property csrf : String?
    property pending : PendingSignIn?
    # The account that asked to connect another provider
    property linking : String?
    # Where to go after signing in with another provider
    property return_to : String?

    def authenticated? : Bool
      !token.nil?
    end

    # The sign-in that waits for a code, unless it waited too long.
    def pending_sign_in : PendingSignIn?
      pending.try { |waiting| waiting if waiting.expires_at > Azu::Clock.now }
    end
  end

  # The library names the host in its cookies, which would hand them to every subdomain too, and which Crystal refuses for
  # a `__Host-` name. Without it only this host gets them.
  class BrowserCookies < Session::CookieStore(Browser)
    def build_cookie(name : String, value : String, host : String = "") : HTTP::Cookie
      Session.config.validate_cookie_options!
      HTTP::Cookie.new(name, value, path: "/", expires: timeout.from_now, secure: Session.config.cookie_secure,
        http_only: true, samesite: Session.config.cookie_same_site, creation_time: Time.local)
    end
  end

  # Loads the browser's cookie and writes it back when it changed. Paths that applications call are left alone: they
  # never read a cookie.
  class BrowserSession < Session::SessionHandler(Browser)
    MACHINE_ONLY = {"/health", "/ready"}

    def initialize
      super(Session.session)
    end

    def call(context : HTTP::Server::Context)
      path = context.request.path
      return call_next(context) if OAuthHandler.machine_path?(path) || MACHINE_ONLY.includes?(path)
      # These pages show whose browser it is and carry the tokens of their forms
      context.response.headers["Cache-Control"] = "no-store"
      super
    end

    private def load_session(context : HTTP::Server::Context)
      super
      @session.current_session # made now, so that `context.session` always has one
      context.loaded_session = @session.current_session.to_json
    end

    private def save_session(context : HTTP::Server::Context)
      browser = @session.current_session
      return if browser.to_json == context.loaded_session && browser.flash.now.empty?
      super
    end
  end
end

Session.use_store(Authority::BrowserCookies)
Session::Web.accessors(Authority::Browser)
Session.config.store = Authority::BrowserCookies.new
# Made once here because Crystal 1.22 crashes on a program that loads the site and never makes this handler, as
# `azu verify` does to list the contracts
Authority::BrowserSession.new

class HTTP::Server::Context
  # The browser's cookie as it was loaded, to see whether it changed
  property loaded_session : String?
  @signed_in : Authority::Sessions::Current?
  @signed_in_read = false

  # Who is signed in here, or nil.
  def signed_in : Authority::Sessions::Current?
    return @signed_in if @signed_in_read
    @signed_in_read = true
    @signed_in = Session.session.current_session?.try(&.token).try { |token| Authority::Sessions.find(token) }
  end

  # To be read again: the sign-in changed.
  def forget_signed_in : Nil
    @signed_in_read = false
    @signed_in = nil
  end

  def client_ip : String?
    Azu::Handler::ClientAddress.of(request)
  end

  # Who does what this request does, for the services and the audit log.
  def actor : Authority::Actor
    request_id = Azu::RequestContext.current_id
    if user = signed_in.try(&.user)
      Authority::Actor.user(user, client_ip, request_id)
    else
      Authority::Actor.visitor(client_ip, request_id)
    end
  end
end
