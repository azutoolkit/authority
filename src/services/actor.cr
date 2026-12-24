module Authority
  # Who is doing something, as the audit log keeps it and as the services check it.
  record Actor,
    type : String,
    role : Role = Role::User,
    id : String? = nil,
    name : String? = nil,
    ip : String? = nil,
    request_id : String? = nil,
    agent : Agent? = nil do
    # The program that acted for the person, when it was not the person themselves.
    record Agent, id : String, name : String

    def self.user(user : User, ip : String? = nil, request_id : String? = nil) : Actor
      new("user", user.role_level, user.id, user.email, ip, request_id)
    end

    # A task run from a shell on the server: whoever has that already has the database.
    def self.command_line : Actor
      new("cli", Role::SuperAdmin, nil, ENV["USER"]? || ENV["LOGNAME"]?)
    end

    # Someone who has not signed in.
    def self.visitor(ip : String? = nil, request_id : String? = nil) : Actor
      new("visitor", ip: ip, request_id: request_id)
    end

    def self.system : Actor
      new("system")
    end

    def user? : Bool
      type == "user"
    end
  end
end
