module Authority::API
  @[JSON::Serializable::Options(emit_nulls: true)]
  struct ClientView
    include JSON::Serializable

    @[Azu::Doc("The OAuth client id")]
    getter id : String
    getter name : String
    getter description : String?
    getter homepage_uri : String?
    getter logo_uri : String?
    @[Azu::Doc("Whether it keeps a secret; an app in a browser or on a phone cannot")]
    getter? confidential : Bool
    getter? enabled : Bool
    getter redirect_uris : Array(String)
    getter post_logout_redirect_uris : Array(String)
    getter grant_types : Array(String)
    getter scopes : Array(String)
    getter secret_changed_at : Time?
    @[Azu::Doc("Until when the secret before this one still works")]
    getter previous_secret_expires_at : Time?
    getter created_at : Time?
    getter updated_at : Time?

    def initialize(client : Client)
      @id, @name, @description = client.id!, client.name, client.description
      @homepage_uri, @logo_uri = client.homepage_uri, client.logo_uri
      @confidential, @enabled = client.confidential?, client.enabled?
      @redirect_uris, @post_logout_redirect_uris = client.redirect_uri_list, client.post_logout_redirect_uri_list
      @grant_types, @scopes = client.grant_type_list, client.scope_list
      @secret_changed_at = client.secret_changed_at
      @previous_secret_expires_at = client.previous_secret_expires_at.try { |time| time if time > Azu::Clock.now }
      @created_at, @updated_at = client.created_at, client.updated_at
    end
  end

  # An application and its secret, which is shown this once.
  @[JSON::Serializable::Options(emit_nulls: true)]
  struct ClientSecretView
    include JSON::Serializable

    getter client : ClientView
    getter secret : String?

    def initialize(client : Client, @secret : String?)
      @client = ClientView.new(client)
    end
  end

  @[JSON::Serializable::Options(emit_nulls: true)]
  struct ScopeView
    include JSON::Serializable

    @[Azu::Doc("nil for a scope of OpenID Connect, which cannot be changed")]
    getter id : String?
    getter name : String
    getter description : String
    getter? standard : Bool

    def initialize(scope : Scope)
      @id, @name, @description, @standard = scope.id, scope.name, scope.description, false
    end

    def initialize(@name : String, @description : String)
      @id, @standard = nil, true
    end
  end

  struct GrantTypeView
    include JSON::Serializable

    getter name : String
    getter description : String
    getter? needs_secret : Bool

    def initialize(@name : String, @description : String)
      @needs_secret = Authority::Clients::CONFIDENTIAL_GRANTS.includes?(@name)
    end
  end

  @[JSON::Serializable::Options(emit_nulls: true)]
  struct SettingView
    include JSON::Serializable

    getter name : String
    @[Azu::Doc("number or flag")]
    getter kind : String
    getter group : String
    getter label : String
    getter help : String
    getter value : String
    getter default : String
    getter minimum : Int32?
    getter maximum : Int32?
    @[Azu::Doc("Whether the environment sets it, so that it cannot be changed here")]
    getter? locked : Bool
    @[Azu::Doc("The environment variable that sets it")]
    getter variable : String

    def initialize(entry : Authority::Settings::Definition)
      @name, @kind, @group, @label, @help = entry.name, entry.kind.to_s.downcase, entry.group, entry.label, entry.help
      @value, @default = Authority::Settings.value(entry.name), entry.default
      @minimum, @maximum = entry.range.try(&.begin), entry.range.try(&.end)
      @locked, @variable = Authority::Settings.locked?(entry.name), entry.env_name
    end
  end

  # A provider people may sign in with. Its secret never leaves the server.
  @[JSON::Serializable::Options(emit_nulls: true)]
  struct ProviderView
    include JSON::Serializable

    getter name : String
    getter label : String
    getter? configured : Bool
    getter? enabled : Bool
    getter client_id : String?
    getter tenant : String?
    @[Azu::Doc("What to register at the provider as the redirect address")]
    getter callback : String
    getter updated_at : Time?

    def initialize(@name : String, row : IdentityProvider?)
      @label = SocialProviders::NAMES[@name]
      @configured = !row.nil?
      @enabled = row.try(&.disabled_at.nil?) || false
      @client_id = row.try(&.provider_client_id)
      @tenant = row.try(&.options).try(&.["tenant"]?).try(&.as_s?)
      @callback = SocialProviders.callback(@name)
      @updated_at = row.try(&.updated_at)
    end
  end

  struct SigningKeyView
    include JSON::Serializable

    @[Azu::Doc("The kid of the tokens it signs")]
    getter id : String
    getter? signing : Bool
    getter signs_from : Time

    def initialize(key : SigningKey, signer : String)
      @id, @signs_from, @signing = key.id!, key.signs_from, key.id == signer
    end

    # Newest first.
    def self.list : Array(SigningKeyView)
      signer = SigningKeys.ring.id
      SigningKey.query.order_by(signs_from: :desc, id: :desc).all.map { |key| new(key, signer) }
    end
  end

  @[JSON::Serializable::Options(emit_nulls: true)]
  struct AuditEventView
    include JSON::Serializable

    getter id : String
    getter action : String
    @[Azu::Doc("ok, refused, failed, or pending when the server stopped in the middle")]
    getter outcome : String
    getter actor_type : String
    getter actor_id : String?
    getter actor_name : String?
    @[Azu::Doc("The agent that did it for the actor, when it was not the actor themselves")]
    getter agent_name : String?
    getter agent_id : String?
    getter target_type : String?
    getter target_id : String?
    getter target_name : String?
    getter detail : JSON::Any?
    getter ip : String?
    getter request_id : String?
    getter created_at : Time?

    def initialize(event : AuditEvent)
      @id, @action, @outcome = event.id!, event.action, event.outcome
      @actor_type, @actor_id, @actor_name = event.actor_type, event.actor_id, event.actor_name
      @agent_id, @agent_name = event.agent_id, event.agent_name
      @target_type, @target_id, @target_name = event.target_type, event.target_id, event.target_name
      @detail, @ip, @request_id, @created_at = event.detail, event.ip, event.request_id, event.created_at
    end
  end

  struct OverviewView
    include JSON::Serializable

    record Day, date : String, signed_in : Int64, refused : Int64 do
      include JSON::Serializable
    end

    getter users : Int64
    getter disabled_users : Int64
    getter locked_users : Int64
    getter two_factor_users : Int64
    getter clients : Int64
    getter sessions : Int64
    getter consents : Int64
    @[Azu::Doc("Sign-ins of the last two weeks, one entry for each day in UTC")]
    getter sign_ins : Array(Day)
    @[Azu::Doc("The newest events of the audit log that changed something or were refused")]
    getter recent : Array(AuditEventView)

    def initialize(figures : Figures)
      @users, @disabled_users, @locked_users = figures.users, figures.disabled_users, figures.locked_users
      @two_factor_users, @clients = figures.two_factor_users, figures.clients
      @sessions, @consents = figures.sessions, figures.consents
      @sign_ins = figures.sign_ins.map { |day| Day.new(day.date.to_s("%F"), day.signed_in, day.refused) }
      @recent = figures.recent.map { |event| AuditEventView.new(event) }
    end
  end
end
