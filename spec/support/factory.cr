# What the specs need to have around.
module Factory
  PASSWORD = "correct horse battery"

  def self.user(role : Authority::Role = :user, email : String = "#{role.name}-#{Random::Secure.hex(4)}@example.com",
                password : String? = PASSWORD) : Authority::User
    Authority::Accounts.new(Authority::Actor.command_line).create(email, "Ada Lovelace", password, role, verified: true)
  end

  def self.actor(role : Authority::Role) : Authority::Actor
    Authority::Actor.user(user(role))
  end

  # What an authenticator app that knows *secret* shows now.
  def self.app_code(secret : String) : String
    Authority::Totp.code(Authority::Base32.decode(secret).not_nil!, Authority::Totp.step(Azu::Clock.now))
  end

  def self.events(action : String) : Array(Authority::AuditEvent)
    Authority::AuditEvent.where(action: action).order_by(id: :asc).all
  end
end
