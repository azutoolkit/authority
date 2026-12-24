module Authority
  # An application that sends people here to sign in. Its `id` is the OAuth client id. A public client (a browser or
  # native app) has no secret, because everybody who has the app would have it.
  class Client
    include CQL::ActiveRecord::Model(String)
    db_context AuthorityDB, :clients

    property name : String
    property description : String?
    property homepage_uri : String?
    property logo_uri : String?
    property? confidential : Bool
    @[JSON::Field(ignore: true)]
    property secret_digest : String?
    @[JSON::Field(ignore: true)]
    property previous_secret_digest : String?
    property previous_secret_expires_at : Time?
    property secret_changed_at : Time?
    property redirect_uris : String = ""
    property post_logout_redirect_uris : String = ""
    property grant_types : String = ""
    property scopes : String = ""
    property created_by : String?
    property disabled_at : Time?
    # Tokens issued before this moment are no longer honoured
    property tokens_valid_from : Time?
    property created_at : Time?
    property updated_at : Time?

    def initialize(@name : String, @confidential : Bool)
    end

    # The client, when it may be used.
    def self.enabled(id : String) : Client?
      find_by(id: id, disabled_at: nil) unless id.empty? || id.size > 64
    end

    # Whether it was registered for *type*, one of `Clients::GRANT_TYPES`.
    def may_use?(type : String) : Bool
      grant_type_list.includes?(type)
    end

    # Whether a token issued at *time* still counts for this application. Tokens carry whole seconds.
    def honours?(time : Time) : Bool
      enabled? && tokens_valid_from.try { |start| time.to_unix < start.to_unix } != true
    end

    def redirect_uri_list : Array(String)
      WordList.parse(redirect_uris)
    end

    def post_logout_redirect_uri_list : Array(String)
      WordList.parse(post_logout_redirect_uris)
    end

    def grant_type_list : Array(String)
      WordList.parse(grant_types)
    end

    def scope_list : Array(String)
      WordList.parse(scopes)
    end

    def enabled? : Bool
      disabled_at.nil?
    end
  end
end
