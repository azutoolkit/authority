module Authority
  # What an agent may do for its person: read what they may read, or also ask for changes, which wait for a person.
  enum AgentAccess
    Read
    Write

    # The scopes with which an application gets this from a person.
    def self.scopes : Hash(String, AgentAccess)
      {"authority:read" => Read, "authority:write" => Write}
    end

    def self.of(scopes : Array(String)) : AgentAccess?
      AgentAccess.scopes.compact_map { |name, access| access if scopes.includes?(name) }.max?
    end

    def name : String
      to_s.underscore
    end

    # The role an agent has when it acts for someone with *role*: never more than theirs, and never a super admin's.
    def limit(role : Role) : Role
      {role, write? ? Role::Admin : Role::Viewer}.min
    end
  end
end
