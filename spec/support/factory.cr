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

module Factory
  # The access token *client* gets when *user* signs in to it and allows *scope*.
  def self.access_token(user : Authority::User, client : Authority::Client, secret : String, scope : String) : String
    browser = Browser.new
    browser.sign_in(user)
    page = browser.get(authorize_path(client, {"scope" => scope}))
    page = browser.submit_page(page, {"decision" => "approve"}) unless page.status_code == 302
    code = URI::Params.parse(URI.parse(page.location.not_nil!).query.to_s)["code"]
    answer = Browser.new.post("/oauth/token", form: {
      "grant_type" => "authorization_code", "code" => code, "redirect_uri" => client.redirect_uri_list.first,
      "client_id" => client.id!, "client_secret" => secret, "code_verifier" => VERIFIER,
    })
    JSON.parse(answer.body)["access_token"].as_s
  end
end
