module Authority
  # What an application may ask a person for.
  class Scopes
    # OpenID Connect's own, and those for agents that work on this server (`AgentAccess`). The words are what a person reads on the consent page.
    STANDARD = {
      "openid"            => "Know who you are: your account, name and email address",
      "profile"           => "See your name and picture",
      "email"             => "See your email address",
      "offline_access"    => "Keep access while you are not using it",
      "authority:read"    => "Read accounts, applications and the audit log of this server for you, as far as you may",
      "dashboard:observe" => "Look at the dashboard of a deployed application, once somebody approved it",
      "authority:write"   => "Ask for changes to accounts and applications of this server for you; a person decides each one",
    }

    NAME = /\A[a-zA-Z0-9][a-zA-Z0-9:._\/-]{0,99}\z/

    def self.names : Array(String)
      STANDARD.keys + Scope.query.order_by(name: :asc).all.map(&.name)
    end

    # The description of each of *names*, in their order.
    def self.describe(names : Array(String)) : Hash(String, String)
      own = names - STANDARD.keys
      known = own.empty? ? {} of String => String : Scope.where(name: own).all.to_h { |scope| {scope.name, scope.description} }
      names.to_h { |name| {name, STANDARD[name]? || known[name]? || name} }
    end

    def initialize(@actor : Actor)
      raise Forbidden.new("Only an administrator changes scopes") unless @actor.role >= Role::Admin
    end

    def create(name : String, description : String) : Scope
      raise Invalid.new("name", "must be 1 to 100 letters, digits or : . _ / -") unless name.matches?(NAME)
      raise Conflict.new("There is a scope named #{name} already") if STANDARD.has_key?(name)
      scope = Scope.new(name, checked(description))
      Audit.critical("scope.create", @actor, target(scope)) do
        scope.save!
      rescue CQL::RecordNotUnique
        raise Conflict.new("There is a scope named #{name} already")
      end
      scope
    end

    def describe(scope : Scope, description : String) : Scope
      text = checked(description)
      Audit.critical("scope.update", @actor, target(scope), {from: scope.description, to: text}) do
        scope.update_columns(description: text, updated_at: Azu::Clock.now)
      end
      scope
    end

    # Refused while an application may still ask for it.
    def delete(scope : Scope) : Nil
      users = Client.query.all.select(&.scope_list.includes?(scope.name)).map(&.name)
      raise Conflict.new("#{users.join(", ")} may still ask for #{scope.name}") unless users.empty?
      Audit.critical("scope.delete", @actor, target(scope)) { scope.delete! }
    end

    private def checked(description : String) : String
      text = description.strip
      raise Invalid.new("description", "must be 1 to 200 characters on one line") if text.empty? || text.size > 200 || text.matches?(/\p{C}/)
      text
    end

    private def target(scope : Scope) : Audit::Target
      Audit::Target.new("scope", scope.id, scope.name)
    end
  end
end
