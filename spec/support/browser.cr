# A browser with its own cookies, that fills in the forms of the pages it is shown.
class Browser
  getter client : Azu::Testing::Client

  def initialize
    @client = Azu::Testing::Client.new(handlers: Browser.handlers)
  end

  # For the simulation, whose clients share its network and clock.
  def initialize(@client : Azu::Testing::Client)
  end

  def self.handlers : Array(HTTP::Handler)
    # Azu keeps one CSRF handler for the process, which the last browser's chain holds; both chains end the same way
    Azu::Handler::CSRF.default(defer_secret: true).next = nil
    Authority.handlers
  end

  delegate get, post, to: @client

  # Calls the administration API as the console does.
  def api(method : String, path : String, body = nil, headers = HTTP::Headers{"X-Requested-With" => "authority"})
    headers = headers.dup
    headers["Content-Type"] = "application/json" if body
    client.request(method, "/api/v1#{path}", headers: headers, body: body.try(&.to_json))
  end

  # A browser in which *user* is signed in, without going through the form.
  def self.of(user : Authority::User) : Browser
    new.tap do |browser|
      browser.sign_in(user)
      raise "#{user.email} is not signed in" unless browser.api("GET", "/me").status_code == 200
    end
  end

  def self.of(role : Authority::Role) : Browser
    of(Factory.user(role))
  end

  # Opens the page at *path* and sends its form (the first, or the one with *action*) with *fields* filled in.
  def submit(path : String, fields : Hash(String, String), action : String? = nil)
    submit_page(get(path), fields, action)
  end

  def submit_page(page, fields : Hash(String, String), action : String? = nil)
    raise "the page answered #{page.status_code}, not 200" unless page.status_code == 200
    form = page.body.scan(/<form.*?<\/form>/m).map(&.[0]).find { |text| action.nil? || text.includes?(%(action="#{action}")) }
    form = form || raise "no form for #{action} on the page:\n#{page.body}"
    target = form.match!(/action="([^"]*)"/)[1]
    hidden = form.scan(/<input type="hidden" name="([^"]*)" value="([^"]*)"/).to_h { |match| {match[1], HTML.unescape(match[2])} }
    csrf = form.match(/name="_csrf" value="([^"]*)"/)
    hidden["_csrf"] = HTML.unescape(csrf[1]) if csrf
    post(HTML.unescape(target), form: hidden.merge(fields))
  end

  def sign_in(user : Authority::User, password : String = Factory::PASSWORD, path : String = "/sign-in")
    submit(path, {"email" => user.email, "password" => password}, "/sign-in")
  end
end

module Factory
  APP      = "https://app.example.com/callback"
  VERIFIER = "a-verifier-that-is-long-enough-for-the-specification-0123"

  def self.client(confidential : Bool = true, grants : Array(String) = ["authorization_code", "refresh_token"],
                  redirect_uris : Array(String) = [APP], scopes : Array(String) = ["openid", "profile", "email"]) : {Authority::Client, String}
    input = Authority::Clients::Input.new("Notes", confidential, redirect_uris, ["https://app.example.com/bye"], grants, scopes)
    client, secret = Authority::Clients.new(Authority::Actor.command_line).create(input)
    {client, secret || ""}
  end

  def self.challenge(verifier : String = VERIFIER) : String
    Base64.urlsafe_encode(OpenSSL::Digest.new("SHA256").update(verifier).final, padding: false)
  end

  # Where an application sends a person.
  def self.authorize_path(client : Authority::Client, extra : Hash(String, String) = {} of String => String) : String
    params = {"client_id" => client.id!, "redirect_uri" => client.redirect_uri_list.first, "response_type" => "code",
              "scope" => "openid email", "state" => "st4te", "code_challenge" => challenge, "code_challenge_method" => "S256"}
    "/oauth/authorize?#{URI::Params.encode(params.merge(extra))}"
  end
end
