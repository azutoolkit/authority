module Authority
  # What an administrator can change while the server runs. A value comes from the environment
  # (`AUTHORITY_<NAME>`, which locks it), else from the `settings` table, else from the default here.
  module Settings
    enum Kind
      Number
      Flag
    end

    record Definition, name : String, kind : Kind, default : String, group : String, label : String, help : String,
      range : Range(Int32, Int32)? = nil do
      def env_name : String
        "AUTHORITY_#{name.upcase}"
      end

      # What is wrong with *value*, or nil.
      def problem(value : String) : String?
        case kind
        in .flag?
          "must be true or false" unless value.in?("true", "false")
        in .number?
          number = value.to_i?
          return "must be a whole number" unless number
          range.try { |limits| "must be between #{limits.begin} and #{limits.end}" unless limits.includes?(number) }
        end
      end
    end

    CATALOG = [
      Definition.new("password_min_length", :number, "12", "Sign-in", "Shortest password",
        "Characters a new password needs. Existing passwords keep working.", 8..72),
      Definition.new("lockout_threshold", :number, "5", "Sign-in", "Failed sign-ins before a lock",
        "Wrong passwords in a row that lock an account for a while.", 3..100),
      Definition.new("lockout_minutes", :number, "15", "Sign-in", "Length of a lock in minutes",
        "How long a locked account refuses every password.", 1..1440),
      Definition.new("two_factor_console", :flag, "false", "Sign-in", "Second factor for the console",
        "Everyone who uses the console sets up an authenticator app before anything else."),
      Definition.new("session_hours", :number, "12", "Sessions", "Session lifetime in hours",
        "A person signs in again after this long, whatever they do.", 1..720),
      Definition.new("session_idle_minutes", :number, "120", "Sessions", "Idle time in minutes",
        "A session unused for this long ends.", 5..43200),
      Definition.new("sign_up", :flag, "false", "Accounts", "People may sign up",
        "Shows a sign-up page. Off, only administrators make accounts."),
      Definition.new("social_sign_up", :flag, "false", "Accounts", "Sign up with another provider",
        "Makes an account on the first sign-in with Google, GitHub and the like. Off, people connect one to an account they have."),
      Definition.new("access_token_minutes", :number, "15", "Tokens", "Access token lifetime in minutes",
        "An application that checks tokens by itself accepts one until it expires, even when it was revoked here.", 1..1440),
      Definition.new("refresh_token_days", :number, "30", "Tokens", "Longest time without signing in, in days",
        "An application that stays signed in sends the person back here after this long.", 1..365),
      Definition.new("refresh_token_idle_days", :number, "14", "Tokens", "Idle time of an application in days",
        "An application that does not renew its access for this long sends the person back here.", 1..365),
    ]

    # How long another process may keep serving a value that was changed.
    CACHE_FOR = 5.seconds

    @@stored : Hash(String, String)?
    @@read_at : Time::Instant?
    @@lock = Mutex.new

    def self.password_min_length : Int32
      number("password_min_length")
    end

    def self.lockout_threshold : Int32
      number("lockout_threshold")
    end

    def self.lockout_time : Time::Span
      number("lockout_minutes").minutes
    end

    def self.session_lifetime : Time::Span
      number("session_hours").hours
    end

    def self.session_idle_time : Time::Span
      number("session_idle_minutes").minutes
    end

    def self.sign_up? : Bool
      value("sign_up") == "true"
    end

    def self.social_sign_up? : Bool
      value("social_sign_up") == "true"
    end

    def self.two_factor_console? : Bool
      value("two_factor_console") == "true"
    end

    def self.access_lifetime : Time::Span
      number("access_token_minutes").minutes
    end

    # The longest an application may renew its access without the person.
    def self.refresh_lifetime : Time::Span
      number("refresh_token_days").days
    end

    def self.refresh_idle_time : Time::Span
      {number("refresh_token_idle_days").days, refresh_lifetime}.min
    end

    def self.definition(name : String) : Definition
      CATALOG.find { |entry| entry.name == name } || raise NotFound.new("There is no setting named #{name}")
    end

    def self.value(name : String) : String
      entry = definition(name)
      locked_value(entry) || stored[name]? || entry.default
    end

    # Whether the environment sets *name*, so that it cannot be changed here.
    def self.locked?(name : String) : Bool
      !locked_value(definition(name)).nil?
    end

    # Changes one setting, for every process within `CACHE_FOR`.
    def self.change(name : String, value : String, actor : Actor) : Nil
      raise Forbidden.new("Only an administrator changes settings") unless actor.role >= Role::Admin
      entry = definition(name)
      raise Conflict.new("#{entry.env_name} is set in the environment, so #{name} cannot be changed here") if locked?(name)
      entry.problem(value).try { |problem| raise Invalid.new(name, problem) }

      Audit.critical("setting.change", actor, Audit::Target.new("setting", name, entry.label),
        {from: self.value(name), to: value}) do
        AuthorityDB.insert.into(:settings)
          .values(id: CQL::ULIDCompat.generate, name: name, value: value, updated_by: actor.id)
          .on_conflict(:name).do_update(:value, :updated_by).commit
      end
      forget
    end

    # Goes back to the default.
    def self.reset(name : String, actor : Actor) : Nil
      raise Forbidden.new("Only an administrator changes settings") unless actor.role >= Role::Admin
      entry = definition(name)
      Audit.critical("setting.reset", actor, Audit::Target.new("setting", name, entry.label), {from: value(name), to: entry.default}) do
        Setting.where(name: name).delete_all
      end
      forget
    end

    # Refuses to start on an environment value that means nothing.
    def self.check_environment : Nil
      CATALOG.each do |entry|
        next unless value = ENV[entry.env_name]?.presence
        entry.problem(value).try { |problem| raise ArgumentError.new("#{entry.env_name} #{problem}") }
      end
    end

    def self.forget : Nil
      @@lock.synchronize { @@stored = nil }
    end

    private def self.number(name : String) : Int32
      value(name).to_i
    end

    private def self.locked_value(entry : Definition) : String?
      ENV[entry.env_name]?.presence
    end

    private def self.stored : Hash(String, String)
      @@lock.synchronize do
        known, read_at = @@stored, @@read_at
        return known if known && read_at && Azu::Clock.instant - read_at < CACHE_FOR
        rows = Setting.all.to_h { |row| {row.name, row.value} }
        @@read_at = Azu::Clock.instant
        @@stored = rows.select { |name, value| CATALOG.any? { |entry| entry.name == name && entry.problem(value).nil? } }
      end
    end
  end
end
