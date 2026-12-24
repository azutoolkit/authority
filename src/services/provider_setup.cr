module Authority
  # Everything that changes which other providers people may sign in with.
  class ProviderSetup
    # What a person fills in. Without a secret the one that is kept stays.
    record Input, client_id : String, secret : String? = nil, tenant : String? = nil, enabled : Bool = true

    def initialize(@actor : Actor)
      raise Forbidden.new("Only an administrator changes providers") unless @actor.role >= Role::Admin
    end

    # Sets *name* up, or changes how it is set up.
    def save(name : String, input : Input) : IdentityProvider
      raise NotFound.new("There is no provider named #{name}") unless SocialProviders::NAMES.has_key?(name)
      row = IdentityProvider.find_by(name: name)
      check(name, input, new: row.nil?)
      row ||= IdentityProvider.new(name, "", "")
      row.provider_client_id = input.client_id.strip
      input.secret.presence.try { |secret| row.sealed_secret = SocialProviders.seal(name, secret) }
      row.options = input.tenant.presence.try { |tenant| JSON.parse({tenant: tenant.strip}.to_json) } if name == "microsoft"
      row.disabled_at = input.enabled ? nil : (row.disabled_at || Azu::Clock.now)

      detail = {client_id: row.provider_client_id, enabled: input.enabled, new_secret: !input.secret.presence.nil?}
      Audit.critical("provider.save", @actor, target(name), detail) { row.save! }
      row
    end

    # Nobody signs in with it any more. The accounts people connected stay connected, should it come back.
    def delete(name : String) : Nil
      row = IdentityProvider.find_by(name: name) || raise NotFound.new("#{name} is not set up")
      Audit.critical("provider.delete", @actor, target(name)) { row.delete! }
    end

    private def check(name : String, input : Input, new : Bool) : Nil
      errors = {} of String => Array(String)
      errors["client_id"] = ["must be 1 to 300 characters without spaces"] unless word?(input.client_id.strip, 300)
      secret = input.secret.presence
      if secret.nil?
        errors["secret"] = ["is needed the first time"] if new
      elsif secret.size > 4000
        errors["secret"] = ["must be at most 4000 characters"]
      end
      tenant = input.tenant.presence
      errors["tenant"] = ["must be a tenant id or a domain"] if tenant && !tenant.strip.matches?(/\A[a-zA-Z0-9.-]{1,100}\z/)
      raise Invalid.new(errors) unless errors.empty?
    end

    private def word?(text : String, max : Int32) : Bool
      (1..max).includes?(text.size) && !text.matches?(/[\s\p{C}]/)
    end

    private def target(name : String) : Audit::Target
      Audit::Target.new("provider", name, SocialProviders::NAMES[name])
    end
  end
end
