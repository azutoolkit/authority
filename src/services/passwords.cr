module Authority
  # Which passwords are accepted, and how they are kept (bcrypt).
  module Passwords
    # bcrypt reads no further than this
    MAX_BYTES = 72

    # A digest nobody knows the password of, checked when there is no account: a sign-in takes the same time then.
    DECOY = CQL::ActiveRecord::SecurePassword.digest(Random::Secure.hex(16)) || raise("bcrypt refused the decoy")

    # Raises `Invalid` unless *password* may be used by the person with *email* and *name*.
    def self.check(password : String, email : String, name : String, field : String = "password") : Nil
      problems = problems(password, email, name)
      raise Invalid.new({field => problems}) unless problems.empty?
    end

    def self.problems(password : String, email : String, name : String) : Array(String)
      problems = [] of String
      minimum = Settings.password_min_length
      problems << "must be at least #{minimum} characters" if password.size < minimum
      problems << "must be at most #{MAX_BYTES} bytes" if password.bytesize > MAX_BYTES
      problems << "must not contain a NUL character" if password.includes?('\0')
      problems << "is too easy to guess" if password.each_char.uniq.size < 5
      problems << "must not contain your name or email" if personal?(password, email, name)
      problems
    end

    def self.digest(password : String) : String
      CQL::ActiveRecord::SecurePassword.digest(password) || raise Invalid.new("password", "must be at most #{MAX_BYTES} bytes")
    end

    def self.matches?(digest : String?, password : String) : Bool
      matched = CQL::ActiveRecord::SecurePassword.matches?(digest || DECOY, password)
      matched && !digest.nil?
    end

    private def self.personal?(password : String, email : String, name : String) : Bool
      lowered = password.downcase
      [email.partition('@').first, *name.split].any? do |part|
        part.size >= 4 && lowered.includes?(part.downcase)
      end
    end
  end
end
