module Authority::API
  # The person who calls, signed in with the browser's cookie.
  class Caller < Azu::Auth::Principal
    getter current : Authority::Sessions::Current

    def self.of(context : HTTP::Server::Context) : Caller?
      context.signed_in.try { |current| new(current) }
    end

    def initialize(@current : Authority::Sessions::Current)
    end

    def id : String
      current.user.id!
    end

    def name : String?
      current.user.email
    end

    def roles : Enumerable(String)
      [current.user.role_level.name]
    end

    def auth_scheme : Symbol
      :cookie
    end

    def amr : Enumerable(String)
      current.session.amr
    end

    # People of the console must have a second factor when the settings say so.
    def enrolment_pending? : Bool
      Authority::TwoFactor.required?(current.user) && !Authority::TwoFactor.enabled?(current.user)
    end
  end
end
