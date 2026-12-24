module Authority
  # What a service refuses, in words the caller may show. Anything else that is raised is a fault.
  abstract class Refusal < Exception
  end

  # The input breaks a rule. `errors` says which field and why.
  class Invalid < Refusal
    getter errors : Hash(String, Array(String))

    def initialize(@errors : Hash(String, Array(String)))
      super(@errors.map { |field, messages| "#{field} #{messages.join(", ")}" }.join("; "))
    end

    def self.new(field : String, message : String) : Invalid
      new({field => [message]})
    end
  end

  # The actor may not do this.
  class Forbidden < Refusal
  end

  # The state does not allow it: a taken email, the last super admin.
  class Conflict < Refusal
  end

  class NotFound < Refusal
  end

  # A sign-in that did not succeed. The message never says which part was wrong.
  class SignInRefused < Refusal
  end

  class TooManyAttempts < Refusal
    getter retry_after : Time::Span

    def initialize(@retry_after : Time::Span)
      super("Too many attempts. Try again in #{{@retry_after.total_minutes.ceil.to_i, 1}.max} minutes")
    end
  end
end
