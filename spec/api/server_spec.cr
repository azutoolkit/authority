require "../spec_helper"

describe "the API for the server" do
  it "registers an application, shows its secret once and gives it a new one" do
    admin = Browser.of(:admin)
    form = {name: "Notes", confidential: true, redirect_uris: ["https://app.example.com/callback"]}
    made = admin.api("POST", "/clients", form)
    made.status_code.should eq 201
    secret = made.json["secret"].as_s
    path = "/clients/#{made.json["client"]["id"]}"
    admin.api("GET", path).body.should_not contain "secret_digest"
    admin.api("GET", "/clients?q=note").body.should_not contain secret

    again = admin.api("POST", "#{path}/secret", {overlap_hours: 24}).json
    again["secret"].should_not eq secret
    again["client"]["previous_secret_expires_at"].as_s?.should_not be_nil
    admin.api("POST", "#{path}/secret", {overlap_hours: 1000}).status_code.should eq 422

    admin.api("PUT", path, form.merge({name: "Notebook"})).json["name"].should eq "Notebook"
    admin.api("PUT", path, form.merge({redirect_uris: ["http://evil.example.com/"]})).status_code.should eq 422
    admin.api("POST", "#{path}/disable").json["enabled"].should be_false
    admin.api("GET", "/clients?status=disabled").json["items"].size.should eq 1
    admin.api("POST", "#{path}/enable").json["enabled"].should be_true
    admin.api("DELETE", path).status_code.should eq 204
    admin.api("GET", path).status_code.should eq 404
  end

  it "keeps its own scopes beside the standard ones" do
    admin = Browser.of(:admin)
    made = admin.api("POST", "/scopes", {name: "notes.read", description: "Read your notes"})
    made.status_code.should eq 201
    path = "/scopes/#{made.json["id"]}"
    admin.api("POST", "/scopes", {name: "openid", description: "x"}).status_code.should be >= 409
    admin.api("PATCH", path, {description: "Read all your notes"}).json["description"].should eq "Read all your notes"
    names = admin.api("GET", "/scopes").json["items"].as_a.map(&.["name"].as_s)
    names.should contain "openid"
    names.should contain "notes.read"
    admin.api("DELETE", path).status_code.should eq 204
  end

  it "takes a permission back for someone" do
    user = Factory.user
    client, _ = Factory.client
    Authority::Consents.grant(user, client, ["openid"], Authority::Actor.user(user))
    admin = Browser.of(:admin)
    listed = admin.api("GET", "/consents?client_id=#{client.id}").json["items"]
    listed[0]["user"]["name"].should eq user.email
    admin.api("DELETE", "/consents/#{listed[0]["id"]}").status_code.should eq 204
    Authority::Consents.of(user).should be_empty
  end

  it "changes a setting, which counts at once, and puts it back" do
    admin = Browser.of(:admin)
    changed = admin.api("PUT", "/settings/password_min_length", {value: "20"})
    changed.json["value"].should eq "20"
    admin.api("POST", "/users", {email: "a@example.com", name: "A"})
    Authority::Settings.password_min_length.should eq 20
    admin.api("PUT", "/settings/password_min_length", {value: "2"}).status_code.should eq 422
    admin.api("PUT", "/settings/nothing", {value: "2"}).status_code.should eq 404
    admin.api("DELETE", "/settings/password_min_length").json["value"].should eq "12"

    ENV["AUTHORITY_LOCKOUT_MINUTES"] = "30"
    begin
      setting = admin.api("GET", "/settings").json["items"].as_a.find! { |item| item["name"] == "lockout_minutes" }
      {setting["value"], setting["locked"]}.should eq({"30", true})
      admin.api("PUT", "/settings/lockout_minutes", {value: "5"}).status_code.should eq 409
    ensure
      ENV.delete("AUTHORITY_LOCKOUT_MINUTES")
    end
  end

  it "sets a provider up without ever showing its secret" do
    admin = Browser.of(:admin)
    admin.api("PUT", "/identity-providers/github", {client_id: "abc"}).status_code.should eq 422
    saved = admin.api("PUT", "/identity-providers/github", {client_id: "abc", secret: "very secret"})
    saved.json["enabled"].should be_true
    kept = Authority::IdentityProvider.find_by!(name: "github").sealed_secret
    kept.should_not contain "very secret"
    admin.api("PUT", "/identity-providers/github", {client_id: "abd", enabled: false}).json["enabled"].should be_false
    Authority::IdentityProvider.find_by!(name: "github").sealed_secret.should eq kept
    admin.api("GET", "/identity-providers").body.should_not contain "secret"
    Authority::AuditEvent.query.all.map(&.detail).to_json.should_not contain "very secret"
    admin.api("DELETE", "/identity-providers/github").status_code.should eq 204
    admin.api("PUT", "/identity-providers/myspace", {client_id: "abc", secret: "x"}).status_code.should eq 404
  end

  it "counts what is there" do
    Factory.client
    user = Factory.user
    visitor = Browser.new
    visitor.sign_in(user, "wrong password here")
    overview = Browser.of(:viewer).api("GET", "/overview").json
    overview["users"].should eq 2
    overview["clients"].should eq 1
    overview["sessions"].should eq 1
    overview["sign_ins"].size.should eq 14
    today = overview["sign_ins"][13]
    {today["signed_in"], today["refused"]}.should eq({1, 1})
    sign_ins = overview["recent"].as_a.select { |row| row["action"] == "session.sign_in" }
    sign_ins.map(&.["outcome"]).should eq ["refused"]
  end

  it "makes a new signing key for a super admin, and shows no key" do
    boss = Browser.of(:super_admin)
    before = boss.api("GET", "/signing-keys").json["items"].size
    made = boss.api("POST", "/signing-keys", {immediately: false})
    made.status_code.should eq 201
    made.json["items"].size.should eq before + 1
    made.body.should_not contain "PRIVATE"
    made.body.should_not contain "sealed"
  ensure
    AuthorityDB.exec("TRUNCATE signing_keys")
    Authority::SigningKeys.forget
  end

  it "describes itself" do
    document = Browser.of(:viewer).api("GET", "/openapi.json")
    document.headers["Content-Type"].should start_with "application/json"
    document.json["openapi"].as_s.should start_with "3.1"
    # A route without a summary has nothing to say in the console's or an agent's list
    document.json["paths"].as_h.each_value do |methods|
      methods.as_h.each_value { |operation| operation["summary"].as_s.should_not be_empty if operation.as_h? }
    end
  end
end
