module Authority::API
  @[JSON::Serializable::Options(emit_nulls: true)]
  struct UserView
    include JSON::Serializable

    getter id : String
    getter email : String
    getter name : String
    getter role : String
    @[Azu::Doc("active, locked (for a while, after wrong passwords) or disabled")]
    getter status : String
    getter? email_verified : Bool
    getter? has_password : Bool
    getter? two_factor : Bool
    getter locked_until : Time?
    getter disabled_at : Time?
    getter last_signed_in_at : Time?
    getter created_at : Time?

    def initialize(user : User, @two_factor : Bool)
      @id, @email, @name, @role = user.id!, user.email, user.name, user.role
      @status = !user.enabled? ? "disabled" : (user.locked? ? "locked" : "active")
      @email_verified = user.email_verified?
      @has_password = !user.password_digest.nil?
      @locked_until = user.locked_until if user.locked?
      @disabled_at = user.disabled_at
      @last_signed_in_at = user.last_signed_in_at
      @created_at = user.created_at
    end

    def self.of(user : User) : UserView
      new(user, Authority::TwoFactor.enabled?(user))
    end

    def self.list(users : Array(User)) : Array(UserView)
      return [] of UserView if users.empty?
      protected_ids = Authenticator.where(user_id: users.map(&.id!)).where.not(confirmed_at: nil).all.map(&.user_id).to_set
      users.map { |user| new(user, protected_ids.includes?(user.id!)) }
    end
  end

  @[JSON::Serializable::Options(emit_nulls: true)]
  struct SessionView
    include JSON::Serializable

    getter id : String
    getter user : Reference
    @[Azu::Doc("How the person proved who they are, in RFC 8176 names: pwd, otp, mfa, fed")]
    getter methods : Array(String)
    getter ip : String?
    getter user_agent : String?
    getter? current : Bool
    getter authenticated_at : Time
    getter last_seen_at : Time
    getter expires_at : Time

    def initialize(session : UserSession, @user : Reference, current : String?)
      @id, @methods, @ip, @user_agent = session.id!, session.amr, session.ip, session.user_agent
      @current = session.id == current
      @authenticated_at, @last_seen_at, @expires_at = session.authenticated_at, session.last_seen_at, session.expires_at
    end

    # *current* is the session that asks.
    def self.list(sessions : Array(UserSession), current : UserSession?) : Array(SessionView)
      users = Reference.users(sessions.map(&.user_id))
      sessions.compact_map { |session| users[session.user_id]?.try { |user| new(session, user, current.try(&.id)) } }
    end
  end

  struct ConsentView
    include JSON::Serializable

    getter id : String
    getter user : Reference
    getter client : Reference
    getter scopes : Array(String)
    getter granted_at : Time

    def initialize(consent : Consent, @user : Reference, @client : Reference)
      @id, @scopes, @granted_at = consent.id!, consent.scope_list, consent.granted_at
    end

    def self.list(consents : Array(Consent)) : Array(ConsentView)
      users = Reference.users(consents.map(&.user_id))
      clients = Reference.clients(consents.map(&.client_id))
      consents.compact_map do |consent|
        user, client = users[consent.user_id]?, clients[consent.client_id]?
        new(consent, user, client) if user && client
      end
    end
  end

  # An account at another provider that signs in to this one.
  @[JSON::Serializable::Options(emit_nulls: true)]
  struct IdentityView
    include JSON::Serializable

    getter id : String
    getter provider : String
    getter label : String
    getter email : String?
    getter last_used_at : Time?
    getter created_at : Time?

    def initialize(identity : Identity)
      @id, @provider, @email = identity.id!, identity.provider, identity.email
      @label = SocialProviders::NAMES[identity.provider]? || identity.provider
      @last_used_at, @created_at = identity.last_used_at, identity.created_at
    end
  end

  # The person who asks.
  struct MeView
    include JSON::Serializable

    getter user : UserView
    getter session : SessionView
    @[Azu::Doc("Whether this server asks a second factor of this account; without one the rest of the API refuses it")]
    getter? two_factor_required : Bool
    getter recovery_codes_left : Int64
    @[Azu::Doc("Whether changes that protect the account ask for its password; without one they need a fresh sign-in")]
    getter? password_needed : Bool
    getter server : ServerView

    def initialize(current : Authority::Sessions::Current, actor : Actor)
      user = current.user
      @user = UserView.of(user)
      @session = SessionView.list([current.session], current.session).first
      @two_factor_required = Authority::TwoFactor.required?(user)
      @recovery_codes_left = Authority::TwoFactor.new(user, actor).recovery_codes_left
      @password_needed = !user.password_digest.nil?
      @server = ServerView.new
    end
  end

  struct ServerView
    include JSON::Serializable

    getter issuer : String = PublicAddress.to_s
    getter version : String = VERSION

    def initialize
    end
  end

  # What an authenticator app needs. Shown once.
  struct EnrolmentView
    include JSON::Serializable

    getter secret : String
    @[Azu::Doc("The otpauth address to show as a QR code")]
    getter uri : String

    def initialize(enrolment : Authority::TwoFactor::Enrolment)
      @secret, @uri = enrolment.secret, enrolment.uri
    end
  end

  # Recovery codes. Shown once.
  struct RecoveryCodesView
    include JSON::Serializable

    getter recovery_codes : Array(String)

    def initialize(@recovery_codes : Array(String))
    end
  end

  struct EndedView
    include JSON::Serializable

    @[Azu::Doc("How many sessions ended")]
    getter ended : Int64

    def initialize(@ended : Int64)
    end
  end
end
