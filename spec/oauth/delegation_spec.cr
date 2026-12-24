require "../spec_helper"

private EXCHANGE = Authority::Clients::TOKEN_EXCHANGE
private SCOPES   = ["openid", "email", "authority:read", "authority:write"]

# The application a person uses, their token for it, and an agent that wants to act for them.
private class Scene
  getter user : Authority::User
  getter notes : Authority::Client
  getter agent : Authority::Client
  getter token : String

  def initialize(role : Authority::Role = :viewer)
    @user = Factory.user(role)
    @notes, notes_secret = Factory.client(scopes: SCOPES)
    @agent, @secret = Factory.client(grants: ["authorization_code", EXCHANGE], scopes: ["openid", "authority:read"])
    @token = Factory.access_token(@user, @notes, notes_secret, "openid email authority:read")
  end

  def allow(scopes = ["openid", "authority:read"]) : Authority::Consent
    Authority::Consents.grant(user, agent, scopes, Authority::Actor.user(user))
  end

  def exchange(scope = "authority:read", extra = {} of String => String) : JSON::Any
    fields = {"grant_type" => EXCHANGE, "client_id" => agent.id!, "client_secret" => @secret, "subject_token" => token,
              "subject_token_type" => "urn:ietf:params:oauth:token-type:access_token", "scope" => scope}
    JSON.parse(Browser.new.post("/oauth/token", form: fields.merge(extra)).body)
  end

  def traded : String
    exchange["access_token"].as_s
  end
end

describe "token exchange" do
  it "gives an agent a token that names the person and the agent, once the person allowed the agent itself" do
    scene = Scene.new
    scene.exchange["error"].should eq "unauthorized_client"
    scene.allow
    answer = scene.exchange
    answer["refresh_token"]?.should be_nil
    claims = Authly::TokenManager.instance.active_claims(answer["access_token"].as_s).not_nil!
    claims["sub"].should eq scene.user.id
    claims["act"]["sub"].should eq scene.agent.id
    claims["scope"].should eq "authority:read"
  end

  it "gives no more than the person allowed the agent, even if the other application has it" do
    scene = Scene.new
    scene.allow(["openid"])
    scene.exchange["error"].should eq "unauthorized_client"
  end

  it "ends with the consent to either application, and with the person" do
    ends = {
      "agent" => ->(scene : Scene) { Authority::Consents.revoke(Authority::Consent.find_by!(client_id: scene.agent.id), Authority::Actor.command_line); nil },
      "notes" => ->(scene : Scene) { Authority::Consents.revoke(Authority::Consent.find_by!(client_id: scene.notes.id), Authority::Actor.command_line); nil },
      "user"  => ->(scene : Scene) { Authority::Accounts.new(Authority::Actor.command_line).disable(scene.user); nil },
    }
    ends.each do |what, change|
      scene = Scene.new
      scene.allow
      change.call(scene)
      scene.exchange["access_token"]?.should be_nil, what
    end
  end

  it "is only for applications that have it, keep a secret and can be allowed" do
    clients = Authority::Clients.new(Authority::Actor.command_line)
    [
      Authority::Clients::Input.new("Agent", true, grant_types: [EXCHANGE], scopes: ["openid"]),
      Authority::Clients::Input.new("Agent", false, [Factory::APP], grant_types: ["authorization_code", EXCHANGE], scopes: ["openid"]),
    ].each do |input|
      expect_raises(Authority::Invalid, "grant_types") { clients.create(input) }
    end
    scene = Scene.new
    scene.allow
    scene.agent.update_columns(grant_types: "authorization_code")
    scene.exchange["access_token"]?.should be_nil
  end

  describe "at /mcp" do
    it "lets the agent in for the person, and stops with their permission" do
      scene = Scene.new
      consent = scene.allow
      agent = McpAgent.new(scene.traded)
      agent.call("users_show", {id: scene.user.id})["structuredContent"]["email"].should eq scene.user.email
      Authority::Consents.revoke(consent, Authority::Actor.user(scene.user))
      agent.send("tools/list").status_code.should eq 401
    end

    it "takes no token without a scope for it" do
      notes, secret = Factory.client
      McpAgent.new(Factory.access_token(Factory.user(:admin), notes, secret, "openid email")).send("tools/list").status_code.should eq 401
    end

    it "gives someone without a role in the console nothing" do
      scene = Scene.new(:user)
      McpAgent.new(scene.token).call("users_list")["isError"].should eq true
    end

    it "takes no token that is bound to a key" do
      client, _ = Factory.client(scopes: SCOPES)
      user = Factory.user(:admin)
      Authority::Consents.grant(user, client, SCOPES, Authority::Actor.user(user))
      now = Time.utc
      claims = {"sub" => user.id!, "cid" => client.id!, "scope" => "authority:read", "iss" => Authority::PublicAddress.to_s,
                "iat" => now.to_unix, "exp" => (now + 1.hour).to_unix, "jti" => Random::Secure.hex(8), "token_type" => "access_token"}
      free = Authly.jwt_encode(claims)
      bound = Authly.jwt_encode(claims.merge({"jti" => Random::Secure.hex(8), "cnf" => {"jkt" => "a-key"}}))
      Authority::OAuth::Delegation.bearer(bound).should be_nil
      Authority::OAuth::Delegation.bearer(free).try(&.user.id).should eq user.id
    end
  end
end
