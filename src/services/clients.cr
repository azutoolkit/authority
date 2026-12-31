module Authority
  # Everything that changes an application registered here.
  class Clients
    DEVICE_GRANT = "urn:ietf:params:oauth:grant-type:device_code"
    # RFC 8693: an agent trades the token of a person for one that names both of them
    TOKEN_EXCHANGE = "urn:ietf:params:oauth:grant-type:token-exchange"
    # Those with a page on which the person allows the application
    ASKING_GRANTS = {"authorization_code", DEVICE_GRANT}
    # What each grant type is called in a token request, and what it means to an administrator.
    GRANT_TYPES = {
      "authorization_code" => "People sign in with a browser",
      "refresh_token"      => "Stays signed in without asking again",
      DEVICE_GRANT         => "People sign in from a device without a browser",
      TOKEN_EXCHANGE       => "Acts for people who allowed it, with the token another application holds for them",
      "client_credentials" => "The application acts for itself",
    }
    # They need a secret to prove who is asking
    CONFIDENTIAL_GRANTS = {"client_credentials", TOKEN_EXCHANGE}
    SECRET_PREFIX       = "authority_cs_"
    # The longest an old secret may keep working after a change
    MAX_OVERLAP = 7.days

    # What a person fills in.
    record Input,
      name : String,
      confidential : Bool,
      redirect_uris : Array(String) = [] of String,
      post_logout_redirect_uris : Array(String) = [] of String,
      grant_types : Array(String) = ["authorization_code", "refresh_token"],
      scopes : Array(String) = ["openid", "profile", "email"],
      description : String? = nil,
      homepage_uri : String? = nil,
      logo_uri : String? = nil

    def initialize(@actor : Actor)
      raise Forbidden.new("Only an administrator changes applications") unless @actor.role >= Role::Admin
    end

    # Registers an application. Returns its secret, which is not kept, or nil for a public one.
    def create(input : Input) : {Client, String?}
      check(input)
      client = Client.new(input.name.strip, input.confidential)
      fill(client, input)
      client.created_by = @actor.id
      secret = new_secret(client) if input.confidential
      Audit.critical("client.create", @actor, Audit::Target.new("client", nil, client.name), summary(client)) do |event|
        client.save!
        event.update_columns(target_id: client.id)
      end
      {client, secret}
    end

    # Changes everything but the kind: a public client cannot become one that keeps a secret, or the reverse.
    def update(client : Client, input : Input) : Client
      raise Invalid.new("confidential", "cannot change: register another application") unless input.confidential == client.confidential?
      check(input)
      before = summary(client)
      fill(client, input)
      Audit.critical("client.update", @actor, target(client), {from: before, to: summary(client)}) { client.save! }
      client
    end

    # Gives a new secret and returns it. The old one works for *overlap* longer, so that a running application can be
    # moved over; at once with zero, for a secret that leaked.
    def rotate_secret(client : Client, overlap : Time::Span = Time::Span.zero) : String
      raise Conflict.new("A public application has no secret") unless client.confidential?
      raise Invalid.new("overlap", "must be between nothing and #{MAX_OVERLAP.days} days") unless Time::Span.zero <= overlap <= MAX_OVERLAP

      old = client.secret_digest
      secret = new_secret(client)
      Audit.critical("client.secret", @actor, target(client), {overlap_hours: overlap.total_hours.to_i}) do
        client.previous_secret_digest = overlap.zero? ? nil : old
        client.previous_secret_expires_at = overlap.zero? ? nil : Azu::Clock.now + overlap
        client.save!
      end
      secret
    end

    # A disabled application can neither sign people in nor use the tokens it holds, not even after `enable`.
    def disable(client : Client) : Client
      Audit.critical("client.disable", @actor, target(client)) do
        now = Azu::Clock.now
        client.update_columns(disabled_at: now, tokens_valid_from: now, updated_at: now)
      end
      client
    end

    def enable(client : Client) : Client
      Audit.critical("client.enable", @actor, target(client)) do
        client.update_columns(disabled_at: nil, updated_at: Azu::Clock.now)
      end
      client
    end

    def delete(client : Client) : Nil
      Audit.critical("client.delete", @actor, target(client)) { client.delete! }
    end

    private def new_secret(client : Client) : String
      secret = Digests.token(SECRET_PREFIX)
      client.secret_digest = Digests.of(secret)
      client.secret_changed_at = Azu::Clock.now
      secret
    end

    private def fill(client : Client, input : Input) : Nil
      client.name = input.name.strip
      client.description = input.description.try(&.strip).presence
      client.homepage_uri = input.homepage_uri.try(&.strip).presence
      client.logo_uri = input.logo_uri.try(&.strip).presence
      client.redirect_uris = WordList.join(input.redirect_uris)
      client.post_logout_redirect_uris = WordList.join(input.post_logout_redirect_uris)
      client.grant_types = WordList.join(input.grant_types)
      client.scopes = WordList.join(input.scopes)
    end

    private def check(input : Input) : Nil
      errors = Hash(String, Array(String)).new { |hash, field| hash[field] = [] of String }
      errors["name"] << "must be 1 to 100 characters on one line" unless one_line?(input.name, 1..100)
      errors["description"] << "must be at most 300 characters on one line" unless one_line?(input.description || "", 0..300)
      {"homepage_uri" => input.homepage_uri, "logo_uri" => input.logo_uri}.each do |field, address|
        errors[field] << "must be an https address" unless address.nil? || address.blank? || https?(address)
      end
      check_addresses(errors, input)
      check_grants(errors, input)
      unknown = input.scopes.reject(&.blank?) - Scopes.names
      errors["scopes"] << "do not exist: #{unknown.join(", ")}" unless unknown.empty?
      errors["scopes"] << "must name at least one" if input.scopes.all?(&.blank?)
      raise Invalid.new(errors.to_h) unless errors.empty?
    end

    private def check_addresses(errors : Hash(String, Array(String)), input : Input) : Nil
      {"redirect_uris" => input.redirect_uris, "post_logout_redirect_uris" => input.post_logout_redirect_uris}.each do |field, addresses|
        addresses.map(&.strip).reject(&.empty?).each do |address|
          Redirects.problem(address, input.confidential).try { |problem| errors[field] << "#{address} #{problem}" }
        end
      end
      if input.grant_types.includes?("authorization_code") && input.redirect_uris.all?(&.blank?)
        errors["redirect_uris"] << "must name at least one, where people return after they sign in"
      end
    end

    private def check_grants(errors : Hash(String, Array(String)), input : Input) : Nil
      unknown = input.grant_types - GRANT_TYPES.keys
      errors["grant_types"] << "do not exist: #{unknown.join(", ")}" unless unknown.empty?
      errors["grant_types"] << "must name at least one" if input.grant_types.empty?
      if input.grant_types.includes?(TOKEN_EXCHANGE) && !input.grant_types.any? { |type| ASKING_GRANTS.includes?(type) }
        errors["grant_types"] << "must include one with which people allow the application, such as authorization_code, for it to act for them"
      end
      # Whoever asks for a dashboard waits for somebody else to approve, which only the device page does
      if DashboardAccess.asked?(input.scopes) && input.grant_types != [DEVICE_GRANT]
        errors["grant_types"] << "must be #{DEVICE_GRANT} alone for the scope #{DashboardAccess::OBSERVE}"
      end
      return if input.confidential
      needing = input.grant_types.select { |type| CONFIDENTIAL_GRANTS.includes?(type) }
      errors["grant_types"] << "need an application with a secret: #{needing.join(", ")}" unless needing.empty?
    end

    private def one_line?(text : String, sizes : Range(Int32, Int32)) : Bool
      sizes.includes?(text.strip.size) && !text.matches?(/\p{C}/)
    end

    private def https?(address : String) : Bool
      uri = URI.parse(address.strip)
      uri.scheme == "https" && !uri.host.presence.nil? && address.size <= 500 && !address.strip.matches?(/[\s\p{C}]/)
    rescue URI::Error
      false
    end

    private def summary(client : Client)
      {confidential: client.confidential?, grant_types: client.grant_type_list, scopes: client.scope_list,
       redirect_uris: client.redirect_uri_list}
    end

    private def target(client : Client) : Audit::Target
      Audit::Target.new("client", client.id, client.name)
    end
  end
end
