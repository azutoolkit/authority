require "option_parser"

module Authority
  # Tasks run from a shell instead of the server: `authority accounts:create ada@example.com "Ada Lovelace"`.
  class CommandLine
    USAGE = <<-TEXT
      Usage:
        authority                                          start the server
        authority worker                                   send the mail, make the changes agents were allowed, delete what has expired
        authority accounts:create EMAIL NAME [--role ROLE] make an account; ROLE is user, viewer, admin or super_admin
        authority accounts:role EMAIL ROLE                 change a role
        authority accounts:password EMAIL                  set a password and end the account's sessions
        authority accounts:unlock EMAIL                    lift a lock after failed sign-ins
        authority db:migrate                               apply pending migrations

      The first account is a super admin unless --role says otherwise.
      Passwords are read from AUTHORITY_ACCOUNT_PASSWORD, or asked for.
      TEXT

    def self.run(arguments : Array(String)) : Int32
      new(STDIN, STDOUT, STDERR).run(arguments)
    end

    def initialize(@input : IO, @output : IO, @errors : IO)
    end

    # The exit code: 0 done, 1 refused, 2 the call was wrong.
    def run(arguments : Array(String)) : Int32
      role = nil
      rest = arguments.dup
      OptionParser.parse(rest) do |parser|
        parser.on("--role ROLE", "") { |name| role = name }
        parser.on("-h", "--help", "") { rest = ["help"] }
      end
      dispatch(rest, role)
    rescue error : OptionParser::Exception
      usage(error.message)
    rescue error : Refusal
      @errors.puts error.message
      1
    end

    # The arguments each task takes.
    TASKS = {"help" => 0, "worker" => 0, "db:migrate" => 0, "accounts:create" => 2, "accounts:role" => 2, "accounts:password" => 1, "accounts:unlock" => 1}

    private def dispatch(arguments : Array(String), role : String?) : Int32
      task = arguments.shift? || "help"
      expected = TASKS[task]? || return usage("There is no task named #{task}")
      return usage("#{task} takes #{expected} arguments, got #{arguments.size}") unless arguments.size == expected

      case task
      when "worker"            then work
      when "db:migrate"        then migrate
      when "accounts:create"   then create(arguments[0], arguments[1], role)
      when "accounts:role"     then change_role(arguments[0], arguments[1])
      when "accounts:password" then set_password(arguments[0])
      when "accounts:unlock"   then unlock(arguments[0])
      else                          say(USAGE)
      end
    end

    private def work : Int32
      Authority.work
      0
    end

    private def migrate : Int32
      Authority.migrate!
      say("The database is up to date")
    end

    private def create(email : String, name : String, role_name : String?) : Int32
      Authority.migrate!
      role = role_name ? parse_role(role_name) : (User.query.exists? ? Role::User : Role::SuperAdmin)
      user = accounts.create(email, name, read_password, role, verified: true)
      say("Created #{user.email} (#{user.role})")
    end

    private def change_role(email : String, role_name : String) : Int32
      user = accounts.change_role(find(email), parse_role(role_name))
      say("#{user.email} is now #{user.role}")
    end

    private def set_password(email : String) : Int32
      user = accounts.set_password(find(email), read_password)
      say("Changed the password of #{user.email} and ended its sessions")
    end

    private def unlock(email : String) : Int32
      say("Unlocked #{accounts.unlock(find(email)).email}")
    end

    private def accounts : Accounts
      Accounts.new(Actor.command_line)
    end

    private def find(email : String) : User
      User.with_email(email) || raise NotFound.new("There is no account for #{email}")
    end

    private def parse_role(name : String) : Role
      Role.from_name?(name) || raise Invalid.new("role", "must be one of #{Role.values.map(&.name).join(", ")}")
    end

    private def read_password : String
      if given = ENV["AUTHORITY_ACCOUNT_PASSWORD"]?.presence
        return given
      end
      input = @input
      unless input.is_a?(IO::FileDescriptor) && input.tty?
        raise Invalid.new("password", "is missing: set AUTHORITY_ACCOUNT_PASSWORD or run this in a terminal")
      end
      password = ask(input, "Password: ")
      raise Invalid.new("password", "was typed differently the second time") unless password == ask(input, "Again: ")
      password
    end

    private def ask(input : IO::FileDescriptor, prompt : String) : String
      @errors.print prompt
      answer = input.noecho(&.gets) || ""
      @errors.puts
      answer
    end

    private def say(text : String) : Int32
      @output.puts text
      0
    end

    private def usage(problem : String?) : Int32
      @errors.puts problem if problem
      @errors.puts USAGE
      2
    end
  end
end
