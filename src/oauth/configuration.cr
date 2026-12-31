module Authority::OAuth
  # Connects Authly, which speaks the protocols, to this application's data and pages.
  module Configuration
    CODE_LIFETIME = 1.minute

    def self.apply : Nil
      apply_cookie
      Azu::Mail.config.from ||= Azu::Mail::Address.new("no-reply@#{PublicAddress.uri.host}", "Authority")
      Authly.configure do |config|
        config.issuer = config.base_url = PublicAddress.to_s
        config.algorithm = JWT::Algorithm::RS256
        config.grant_types = Clients::GRANT_TYPES.keys
        config.enforce_pkce = config.enforce_pkce_s256 = true
        config.code_ttl = CODE_LIFETIME
        apply_stores(config)
        apply_pages(config)
      end
      refresh
    end

    # Takes over the settings and signing keys as they are now. Cheap: both are kept in memory for a few seconds.
    def self.refresh : Nil
      config = Authly.config
      config.access_ttl = Settings.access_lifetime
      config.refresh_ttl = Settings.refresh_idle_time
      config.refresh_absolute_ttl = Settings.refresh_lifetime
      config.resources = DashboardTargets.resources

      ring = SigningKeys.ring
      return if config.signing_key_id == ring.id && config.verification_keys == ring.public_pems
      config.verification_keys = ring.public_pems
      config.secret_key = ring.private_pem
      config.public_key = ring.public_pems[ring.id]
      config.signing_key_id = ring.id
    end

    # Over https the cookie is Secure and bound to this host. Plain http is only ever a development machine
    # (`PublicAddress`), where browsers would not send a Secure cookie to every address.
    private def self.apply_cookie : Nil
      https = PublicAddress.https?
      Session.config.cookie_secure = https
      Session.config.allow_insecure_cookies = !https
      Session.config.session_key = https ? "__Host-authority" : "authority"
    end

    private def self.apply_stores(config : Authly::Configuration) : Nil
      limiter = RedisAttemptLimiter.new
      config.clients = ClientDirectory.new
      config.owners = OwnerDirectory.new
      config.token_store = RevocationStore.new
      config.device_code_store = DeviceCodeDirectory.new
      config.state_store = RedisStateStore.new
      config.par_store = RedisPARStore.new
      config.attempt_limiter = limiter
      config.registration_limiter = limiter
      config.dpop_replay_limiter = limiter
    end

    private def self.apply_pages(config : Authly::Configuration) : Nil
      config.authenticate_user = ->(context : HTTP::Server::Context) { signed_in(context) }
      config.login_url = ->(context : HTTP::Server::Context) { sign_in_path(context) }
      config.render_consent = ->ConsentPrompt.call(HTTP::Server::Context, Authly::AuthorizationRequest, String, String)
      config.userinfo = ->OwnerDirectory.userinfo(String)
      config.may_act = ->(request : Authly::MayActRequest) { Delegation.allowed?(request) }
      config.issuance_options = ->options(String, String)
      # An application that is told of a dashboard token writes who came into its own log
      config.introspection_username = ->(subject : String) { User.find_by(id: subject).try(&.email) }
      # Who may sign in is decided in the second one, which knows the browser
      config.social_owner_resolver = ->(profile : Authly::SocialProfile) { "#{profile.provider}:#{profile.uid}".as(String?) }
      config.on_social_authenticated = ->(context : HTTP::Server::Context, profile : Authly::SocialProfile, _subject : String, _token : Authly::AccessToken?) do
        SocialCallback.new(context).call(profile)
      end
    end

    # Only an account with a confirmed address goes on to an application, which may trust that address.
    private def self.signed_in(context : HTTP::Server::Context) : String?
      user = context.signed_in.try(&.user)
      user.id if user && user.email_verified?
    end

    private def self.sign_in_path(context : HTTP::Server::Context) : String
      page = context.signed_in ? "/verify-email" : "/sign-in"
      ReturnPath.append(page, context.request.method == "GET" ? context.request.resource : nil)
    end

    # An application acting for itself needs no refresh token: it can ask again. The others get one when they are
    # registered to stay signed in.
    private def self.options(client_id : String, grant_type : String) : Authly::IssuanceOptions
      own = grant_type == "client_credentials"
      claims = {} of String => Authly::AdditionalClaim
      claims[Standing::GRANT_CLAIM] = grant_type if own
      refresh = !own && (Client.enabled(client_id).try(&.grant_type_list.includes?("refresh_token")) || false)
      Authly::IssuanceOptions.new(PublicAddress.to_s, Time.utc + Authly.config.access_ttl, claims, issue_refresh: refresh)
    end
  end
end
