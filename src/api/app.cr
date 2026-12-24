# The administration API: JSON at `/api/v1`, for the console. It is an Azu app of its own, mounted into the site, with
# the site's sign-in. What each route needs is in `routes.cr`.
module Authority::API
  PREFIX = "/api/v1"
  # Every change carries this header, which another website cannot make a browser send
  CSRF_HEADER = "X-Requested-With"
  CSRF_VALUE  = "authority"

  # The name of the browser's sign-in in the OpenAPI document
  SIGN_IN = "session"

  class_getter app : Azu::App { Azu::App.new(configuration).tap { |app| draw(app) } }

  # The OpenAPI document of these routes. Built once: they do not change while the server runs.
  class_getter document : String do
    info = Azu::OpenAPI::Info.new("Authority", VERSION,
      "The administration API of the Authority console. A change also needs the header #{CSRF_HEADER}: #{CSRF_VALUE}.")
    document = JSON.parse(Azu::OpenAPI.document(app, info).to_json)
    # Azu writes every scheme as a bearer token
    document["components"].as_h["securitySchemes"] = JSON.parse({SIGN_IN => {type: "apiKey", in: "cookie", name: Session.config.session_key}}.to_json)
    document.to_pretty_json
  end

  private def self.configuration : Azu::Configuration
    Azu::Configuration.new.tap do |config|
      config.api_defaults!
      # Never the development error page: a program reads the answer
      config.env = Azu::Environment::Production
      protect(config.auth)
      guard(config.csrf_guard)
    end
  end

  private def self.protect(auth : Azu::Auth::Configuration) : Nil
    auth.enabled = true
    auth.security_scheme_name = SIGN_IN
    auth.role_hierarchy(Role.values.map(&.name))
    auth.default_read_role = Role::Viewer.name
    auth.default_write_role = Role::Admin.name
    auth.unauthorized_message = "Sign in first"
    auth.forbidden_message = "Your role does not allow this"
    auth.agents = :opt_in
    auth.enrolment_error_code = "two_factor_required"
    auth.enrolment_error_message = "Set up two-factor authentication first: this server asks it of everyone who uses the console"
  end

  private def self.guard(csrf : Azu::CSRFGuardConfiguration) : Nil
    csrf.enabled = true
    csrf.check_origin = true
    csrf.header_name = CSRF_HEADER
    csrf.expected_value = CSRF_VALUE
    csrf.error_message = "Send the header #{CSRF_HEADER}: #{CSRF_VALUE} with every change"
  end
end
