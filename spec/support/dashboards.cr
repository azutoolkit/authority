module Factory
  RESOURCE = "https://ledger-production.example.com"

  # An account with two-factor authentication on.
  def self.with_two_factor(user : Authority::User) : Authority::User
    two_factor = Authority::TwoFactor.new(user, Authority::Actor.user(user))
    two_factor.confirm(app_code(two_factor.start.secret))
    user
  end

  # A deployment, whom *askers* may ask to look at and *approvers* approve.
  def self.target(askers = [] of Authority::User, approvers = [] of Authority::User, name = "ledger-production", resource = RESOURCE, max_minutes = 240) : Authority::DashboardTarget
    targets = Authority::DashboardTargets.new(Authority::Actor.command_line)
    targets.create(Authority::DashboardTargets::Input.new(name, resource, max_minutes)).tap do |target|
      askers.each { |user| targets.allow(target, user, true, approvers.includes?(user)) }
      (approvers - askers).each { |user| targets.allow(target, user, false, true) }
    end
  end

  def self.dashboard_client : Authority::Client
    client(confidential: false, grants: [Authority::Clients::DEVICE_GRANT], redirect_uris: [] of String, scopes: ["dashboard:observe"]).first
  end
end

# `azu connect --dashboard`, as far as this server sees it: a key of its own, and a device that waits.
class CommandLine
  getter client : Authority::Client
  getter device_code = ""
  getter user_code = ""
  @pem : String
  @jwk : Hash(String, String)

  def initialize(@client : Authority::Client, @resource : String = Factory::RESOURCE)
    key = OpenSSL::PKey::EC.generate(256)
    point = key.public_key_bytes
    @pem = String.build { |io| key.to_pem(io) }
    @jwk = {"kty" => "EC", "crv" => "P-256", "x" => encode(point[1, 32]), "y" => encode(point[33, 32])}
  end

  # Asks for a code, and returns itself: `CommandLine.new(client).start`.
  def start : self
    answer = JSON.parse(ask_for_code.body)
    @device_code = answer["device_code"]?.try(&.as_s) || raise "no code: #{answer}"
    @user_code = answer["user_code"].as_s
    self
  end

  def ask_for_code(extra = {} of String => String, proof : Bool = true)
    form = {"client_id" => client.id!, "scope" => "dashboard:observe", "resource" => @resource}.merge(extra)
    send("/oauth/device/code", form, proof)
  end

  # Asks for the token, as often as a spec likes.
  def poll(extra = {} of String => String, proof : Bool = true) : JSON::Any
    Authority::DeviceCode.query.update_all(last_polled_at: 1.minute.ago)
    form = {"grant_type" => Authority::Clients::DEVICE_GRANT, "device_code" => device_code, "client_id" => client.id!}
    JSON.parse(send("/oauth/token", form.merge(extra), proof).body)
  end

  def error : String?
    poll["error"]?.try(&.as_s)
  end

  def token : String
    answer = poll
    answer["access_token"]?.try(&.as_s) || raise "no token: #{answer}"
  end

  def thumbprint : String
    Authly::DPoP.thumbprint(@jwk.transform_values { |value| JSON::Any.new(value) })
  end

  private def send(path : String, form : Hash(String, String), proof : Bool)
    headers = HTTP::Headers.new
    headers["DPoP"] = signed(path) if proof
    Browser.new.post(path, form: form, headers: headers)
  end

  private def signed(path : String) : String
    claims = {"jti" => Random::Secure.hex(12), "htm" => "POST", "htu" => Authority::PublicAddress.join(path), "iat" => Time.utc.to_unix}
    JWT.encode(claims, @pem, JWT::Algorithm::ES256, typ: "dpop+jwt", jwk: @jwk)
  end

  private def encode(bytes : Bytes) : String
    Base64.urlsafe_encode(bytes, padding: false)
  end
end
