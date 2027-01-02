# Load .env, .env.<CRYSTAL_ENV> and .env.local before azu is required: Azu::CONFIG reads PORT, HOST and CRYSTAL_ENV
# when it is created. A variable already in the process environment always wins.
require "azu/env"
Azu::Env.load_all
require "azu"
require "azu/dev"
# The same dashboard for listed people on other machines: a private listener, off unless REMOTE_DASHBOARD_PEOPLE names them
require "azu/dev/remote"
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

  # The pages load nothing from elsewhere but the logos of applications. `form-action` is left out on purpose: browsers
  # apply it to the redirect after a form too, and the consent form ends at the application.
  CONTENT_SECURITY_POLICY = "default-src 'none'; style-src 'self'; script-src 'self'; font-src 'self'; connect-src 'self'; " \
                            "img-src 'self' data: https:; base-uri 'none'; frame-ancestors 'none'"

  # A typed array: handing Azu an array of a union of handler classes as Array(HTTP::Handler) corrupts it
  # in optimized builds.
  def self.handlers : Array(HTTP::Handler)
    [
      Azu::Handler::RequestId.new,
      *dev_handlers,
      # Logger outside Rescuer: it logs the status the Rescuer set.
      Azu::Handler::Logger.new,
      Azu::Handler::Rescuer.new,
      Azu::Handler::SecurityHeaders.new(content_security_policy: CONTENT_SECURITY_POLICY),
      Console.new,
      API::AgentDoor.new,
      Azu::Handler::Static.new(except: ["/templates"]),
      BrowserSession.new,
      API::Gate.new,
      # Again inside the session, so that an error page still finds the browser's cookie and does not replace it
      Azu::Handler::Rescuer.new,
      Refusals.new,
      OAuthHandler.new,
      csrf,
    ] of HTTP::Handler
  end

  # The token of a form is kept in the browser's session, so it ends with it.
  def self.csrf : Azu::Handler::CSRF
    Azu.session_adapter ||= Azu::SessionAdapter.new(
      flash: ->(context : HTTP::Server::Context) { context.flash.to_h },
      csrf_token: ->(context : HTTP::Server::Context) { context.session.csrf },
      store_csrf_token: ->(context : HTTP::Server::Context, token : String) { context.session.csrf = token; nil },
    )
    Azu::Handler::CSRF.default(defer_secret: true).tap do |handler|
      handler.strategy = Azu::Handler::CSRF::Strategy::SynchronizerToken
      handler.token_store = Azu::Handler::CSRF::SessionTokenStore.new
    end
  end

  # What the server and the worker both need before the first request or job: settings that make sense, and the address,
  # the stores and the pages of OAuth.
  def self.prepare : Nil
    Settings.check_environment
    OAuth::Configuration.apply
  end

  # Runs the worker until it is told to stop.
  def self.work : Nil
    prepare
    # As the server does: production must not start a worker whose mail goes nowhere
    Azu::CONFIG.mail.check_boot!(Azu::CONFIG.strict_environment?)
    Housekeeping.start
    Azu::MCP::Tasks.app = Azu::App.default # whose routes are the tools
    Azu::Runs.worker(activity_workers: 2, orchestrators: 1).start
    Process.on_terminate { spawn { stop_work } }
    JoobQ.forge(trap_signals: false)
  end

  # Lets what runs finish, and puts back what does not in time.
  private def self.stop_work : Nil
    JoobQPro.shutdown(10.seconds)
    JoobQ.shutdown(10.seconds)
  end

  # The dashboard and the monitor that fills it, in development only (decided when the app boots).
  def self.dev_handlers : Array(HTTP::Handler)
    return [] of HTTP::Handler unless Azu::CONFIG.env.development?

    Azu::Dev::IntegrationEvents.sessions("cookie") # turns on the Sessions view of `azu dev`
    handlers = [Azu::Handler::DevDashboard.new] of HTTP::Handler
    if monitor = Azu::CONFIG.performance_monitor
      handlers << monitor
    end
    handlers
  end
end

require "./models/**"
require "authly"
require "./services/**"
require "./requests/**"
require "./oauth/**"
require "./middleware/**"
require "./mailers/**"
require "./pages/**"
require "./endpoints/**"
require "./api/requests/**"
require "./api/views/**"
require "./api/endpoints/served"
require "./api/**"

# Here, so that `azu routes` and the dashboard list the API with the pages
Azu::App.default.routes { mount Authority::API.app, at: Authority::API::PREFIX }

# After the services they call: what a listed person may run on a deployed server
require "./tasks/**"

# After the services: who looks through the remote dashboard is written down before it opens
Authority::DashboardSessions.install(Azu::CONFIG)
