module Authority
  # Asks again who someone is, before they change what protects their account: a browser left open is not enough.
  module Reauthentication
    # How long ago someone without a password here may have signed in
    RECENT = 10.minutes

    # *password* must be the account's. An account without one, whose person signs in elsewhere, needs a fresh sign-in.
    def self.check!(current : Sessions::Current, password : String) : Nil
      user = current.user
      Attempts.count!("reauthenticate", user.id, 10, 15.minutes)
      if user.password_digest
        raise SignInRefused.new("The password is not right") unless Passwords.matches?(user.password_digest, password)
      elsif Azu::Clock.now - current.session.authenticated_at > RECENT
        raise SignInRefused.new("Sign out and in again first: this needs a fresh sign-in")
      end
    end
  end
end
