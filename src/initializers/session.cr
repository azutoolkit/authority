require "session"

# Checked before the server accepts a connection: production does not start without them.
Azu::Env.require_at_boot "SESSION_SECRET", "AUTHORITY_SECRETS_KEY"

# The browser's cookie. Lax, because applications send people here from other sites; every form carries a token of its own.
Session.configure do |config|
  config.secret = Azu::Env.secret("SESSION_SECRET")
  config.timeout = 30.days
  config.cookie_same_site = HTTP::Cookie::SameSite::Lax
  config.compress_data = true
end
