module Authority
  # What a person may do in the console, lowest first. Everyone can sign in to client applications whatever their role.
  enum Role
    User       # no console
    Viewer     # reads the console
    Admin      # runs it
    SuperAdmin # also manages other super admins

    # The spelling used in the database, in tokens and in the API: `super_admin`.
    def name : String
      to_s.underscore
    end

    def self.from_name?(name : String) : Role?
      values.find { |role| role.name == name }
    end

    def console? : Bool
      self >= Viewer
    end

    # Whether someone of this role may manage an account of *other*'s role, or hand that role out: administrators
    # only, and never upwards.
    def manages?(other : Role) : Bool
      self >= Admin && self >= other
    end
  end
end
