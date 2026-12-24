require "../spec_helper"

describe "the API for your own account" do
  it "shows the account, never what proves it" do
    answer = Browser.of(:viewer).api("GET", "/me")
    answer.json["user"]["role"].should eq "viewer"
    answer.json["session"]["current"].should be_true
    answer.body.should_not contain "digest"
  end

  it "changes the name, and nothing else on the way" do
    user = Factory.user
    Browser.of(user).api("PATCH", "/me", {name: "Grace", role: "super_admin", email: "x@example.com"}).json["name"].should eq "Grace"
    stored = Authority::User.find!(user.id!)
    {stored.name, stored.role, stored.email}.should eq({"Grace", "user", user.email})
  end

  it "asks for the password before the address or the password changes" do
    user = Factory.user
    browser, elsewhere = Browser.of(user), Browser.of(user)
    browser.api("PUT", "/me/email", {email: "new@example.com", password: "wrong"}).status_code.should eq 403
    browser.api("PUT", "/me/password", {current_password: "wrong", password: "a new long password"}).status_code.should eq 403
    browser.api("PUT", "/me/password", {current_password: Factory::PASSWORD, password: "short"}).status_code.should eq 422

    browser.api("PUT", "/me/email", {email: "new@example.com", password: Factory::PASSWORD}).json["email_verified"].should be_false
    Mailbox.all.flat_map(&.to).map(&.to_s).sort!.should eq ["new@example.com", user.email].sort!
    browser.api("PUT", "/me/password", {current_password: Factory::PASSWORD, password: "a new long password"}).status_code.should eq 204
    browser.api("GET", "/me").status_code.should eq 200
    elsewhere.api("GET", "/me").status_code.should eq 401
  end

  it "stops guessing at the password" do
    browser = Browser.of(:user)
    10.times { browser.api("PUT", "/me/password", {current_password: "wrong", password: "a new long password"}) }
    refused = browser.api("PUT", "/me/password", {current_password: Factory::PASSWORD, password: "a new long password"})
    refused.status_code.should eq 429
    refused.headers["Retry-After"].to_i.should be > 0
  end

  it "asks someone without a password for a fresh sign-in" do
    with_fake_clock do |clock|
      user = Factory.user
      browser = Browser.of(user)
      user.update_columns(password_digest: nil)
      clock.advance(11.minutes)
      browser.api("PUT", "/me/password", {password: "a new long password"}).status_code.should eq 403
      Authority::UserSession.where(user_id: user.id!).update_all(authenticated_at: Azu::Clock.now)
      browser.api("PUT", "/me/password", {password: "a new long password"}).status_code.should eq 204
    end
  end

  it "ends its own sessions and nobody else's" do
    user, other = Factory.user, Factory.user
    browser, elsewhere, stranger = Browser.of(user), Browser.of(user), Browser.of(other)
    theirs = Authority::UserSession.find_by!(user_id: other.id!)
    browser.api("GET", "/me/sessions").json["items"].size.should eq 2
    browser.api("DELETE", "/me/sessions/#{theirs.id}").status_code.should eq 404
    browser.api("DELETE", "/me/sessions").json["ended"].should eq 1
    elsewhere.api("GET", "/me").status_code.should eq 401
    stranger.api("GET", "/me").status_code.should eq 200
  end

  it "takes back its own permissions and nobody else's" do
    user, other = Factory.user, Factory.user
    client, _ = Factory.client
    {user, other}.each { |person| Authority::Consents.grant(person, client, ["openid"], Authority::Actor.user(person)) }
    browser = Browser.of(user)
    mine = browser.api("GET", "/me/consents").json["items"].as_a
    mine.map(&.["client"]["name"]).should eq ["Notes"]
    browser.api("DELETE", "/me/consents/#{Authority::Consents.of(other).first.id}").status_code.should eq 404
    browser.api("DELETE", "/me/consents/#{mine.first["id"].as_s}").status_code.should eq 204
    Authority::Consents.of(user).should be_empty
    Authority::Consents.of(other).size.should eq 1
  end

  it "does not take away the last way in" do
    user = Factory.user
    browser = Browser.of(user)
    identity = Authority::Identity.new(user.id!, "github", "1", "ada@example.com")
    identity.save!
    user.update_columns(password_digest: nil)
    browser.api("POST", "/me/identities/#{identity.id}/disconnect", {password: ""}).status_code.should eq 409
    user.update_columns(password_digest: Authority::Passwords.digest(Factory::PASSWORD))
    browser.api("POST", "/me/identities/#{identity.id}/disconnect", {password: "wrong"}).status_code.should eq 403
    browser.api("POST", "/me/identities/#{identity.id}/disconnect", {password: Factory::PASSWORD}).status_code.should eq 204
  end

  it "turns the second factor on, which ends sessions that began without it, and off again" do
    user = Factory.user
    browser, elsewhere = Browser.of(user), Browser.of(user)
    browser.api("POST", "/me/two-factor", {password: "wrong"}).status_code.should eq 403
    secret = browser.api("POST", "/me/two-factor", {password: Factory::PASSWORD}).json["secret"].as_s
    browser.api("POST", "/me/two-factor/confirm", {code: "000000x"}).status_code.should eq 422
    codes = browser.api("POST", "/me/two-factor/confirm", {code: Factory.app_code(secret)}).json["recovery_codes"]
    elsewhere.api("GET", "/me").status_code.should eq 401
    browser.api("GET", "/me").json["recovery_codes_left"].should eq 10
    browser.api("POST", "/me/two-factor/recovery-codes", {password: Factory::PASSWORD}).json["recovery_codes"].should_not eq codes
    browser.api("POST", "/me/two-factor/disable", {password: Factory::PASSWORD}).status_code.should eq 204
    Authority::TwoFactor.enabled?(user).should be_false
  end
end
