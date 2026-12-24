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
      Definition.new("session_hours", :number, "12", "Sessions", "Session lifetime in hours",
        "A person signs in again after this long, whatever they do.", 1..720),
      Definition.new("session_idle_minutes", :number, "120", "Sessions", "Idle time in minutes",
        "A session unused for this long ends.", 5..43200),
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
