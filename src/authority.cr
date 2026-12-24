# Load .env, .env.<CRYSTAL_ENV> and .env.local before azu is required: Azu::CONFIG reads PORT, HOST and CRYSTAL_ENV
# when it is created. A variable already in the process environment always wins.
require "azu/env"
Azu::Env.load_all
require "azu"
require "azu/dev"
require "./initializers/**"
# Only the schema: `azu db:migrate` and Authority.migrate! require the migrations themselves.
require "./db/schema"

# An OAuth 2.1 and OpenID Connect server. Docs: docs/README.md
module Authority
  include Azu
  VERSION = {{ `shards version "#{__DIR__}"`.chomp.stringify }}

  configure do |config|
    config.templates.path = "./public/templates"
  end

  # A typed array: handing Azu an array of a union of handler classes as Array(HTTP::Handler) corrupts it
  # in optimized builds.
  def self.handlers : Array(HTTP::Handler)
    [
      Azu::Handler::RequestId.new,
      *dev_handlers,
      # Logger outside Rescuer: it logs the status the Rescuer set.
      Azu::Handler::Logger.new,
      Azu::Handler::Rescuer.new,
      Azu::Handler::SecurityHeaders.new,
      Azu::Handler::Static.new(except: ["/templates"]),
    ] of HTTP::Handler
  end

  # The dashboard and the monitor that fills it, in development only (decided when the app boots).
  def self.dev_handlers : Array(HTTP::Handler)
    return [] of HTTP::Handler unless Azu::CONFIG.env.development?

    handlers = [Azu::Handler::DevDashboard.new] of HTTP::Handler
    if monitor = Azu::CONFIG.performance_monitor
      handlers << monitor
    end
    handlers
  end
end

require "./models/**"
require "./requests/**"
require "./services/**"
require "./pages/**"
require "./endpoints/**"
