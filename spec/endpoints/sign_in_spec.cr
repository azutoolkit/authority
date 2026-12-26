require "../spec_helper"

private def enable_two_factor(user : Authority::User) : {String, Array(String)}
  service = Authority::TwoFactor.new(user, Authority::Actor.user(user))
  secret = service.start.secret
  {secret, service.confirm(code(secret, -1))}
end

private def code(secret : String, step : Int32 = 0) : String
  Authority::Totp.code(Authority::Base32.decode(secret).not_nil!, Authority::Totp.step(Azu::Clock.now) + step)
end

describe "Signing in" do
  it "takes an email and password, and says so on the page" do
    user = Factory.user
    browser = Browser.new
    browser.get("/").location.should eq "/sign-in"
    browser.sign_in(user).location.should eq "/"
    browser.get("/").body.should contain user.email
    Factory.events("session.sign_in").last.outcome.should eq "ok"
  end

  it "gives the same answer for a wrong password and an unknown address, and keeps what was typed" do
    user = Factory.user
    messages = [user.email, "nobody@example.com"].map do |email|
      browser = Browser.new
      answer = browser.submit("/sign-in", {"email" => email, "password" => "wrong"}, "/sign-in")
      page = browser.get(answer.location.not_nil!).body
      page.should contain email
      page.match!(/role="alert">([^<]*)</)[1]
    end
    messages.uniq.size.should eq 1
  end

  it "escapes what was typed" do
    browser = Browser.new
    answer = browser.submit("/sign-in", {"email" => %("><script>alert(1)</script>), "password" => "x"}, "/sign-in")
    browser.get(answer.location.not_nil!).body.should_not contain "<script>"
  end

  it "goes back to where the person was, on this server only" do
    user = Factory.user
    Browser.new.sign_in(user, path: "/sign-in?return_to=%2Fdevice%3Fuser_code%3DX").location.should eq "/device?user_code=X"
    ["https://evil.example.com", "//evil.example.com", "/\\evil.example.com", "/\t/evil.example.com", "javascript:alert(1)", "evil"].each do |address|
      Browser.new.sign_in(user, path: "/sign-in?#{URI::Params.encode({"return_to" => address})}").location.should eq "/"
    end
  end

  it "refuses a form that another site sends" do
    user = Factory.user
    browser = Browser.new
    browser.post("/sign-in", form: {"email" => user.email, "password" => Factory::PASSWORD}).status_code.should eq 403
    browser.sign_in(user)
    browser.post("/sign-out", form: {} of String => String).status_code.should eq 403
    browser.get("/").status_code.should eq 200
  end

  it "starts over with a new token for forms and a new session" do
    user = Factory.user
    browser = Browser.new
    token = -> { browser.get(browser.get("/sign-in?again=true").status_code == 200 ? "/sign-in?again=true" : "/").body.match!(/name="_csrf" value="([^"]*)"/)[1] }
    before = token.call
    browser.sign_in(user)
    token.call.should_not eq before
    browser.sign_in(user, path: "/sign-in?again=true")
    Authority::UserSession.where(user_id: user.id!, revoked_at: nil).count.should eq 1
  end

  it "keeps nothing that can be read or used elsewhere in the cookie" do
    user = Factory.user
    browser = Browser.new
    answer = browser.sign_in(user, path: "/sign-in?#{URI::Params.encode({"return_to" => "/oauth/authorize?" + "x" * 1900})}")
    cookies = answer.headers.get("Set-Cookie")
    cookies.should_not be_empty
    cookies.each do |cookie|
      cookie.should contain "HttpOnly"
      cookie.should contain "SameSite=Lax"
      cookie.downcase.should_not contain "domain="
      cookie.should_not contain user.id!
      cookie.bytesize.should be < 4096
    end
    browser.get("/").status_code.should eq 200
  end

  it "ends on the server when the person signs out" do
    user = Factory.user
    browser = Browser.new
    browser.sign_in(user)
    browser.submit("/", {} of String => String, "/sign-out").location.should eq "/sign-in"
    Authority::UserSession.where(user_id: user.id!, revoked_at: nil).count.should eq 0
    browser.get("/").location.should eq "/sign-in"
  end

  it "leaves no cookie with someone who only calls the API" do
    {"/health", "/.well-known/jwks.json", "/oauth/userinfo"}.each do |path|
      Browser.new.get(path).headers["Set-Cookie"]?.should be_nil
    end
  end

  it "offers other providers only when there are some" do
    Browser.new.get("/sign-in").body.should_not contain "/sign-in/with"
    FakeProvider.use { Browser.new.get("/sign-in").body.should contain "Continue with GitHub" }
  end

  it "sends the headers that keep other pages out" do
    headers = Browser.new.get("/sign-in").headers
    headers["Content-Security-Policy"].should contain "frame-ancestors 'none'"
    headers["Content-Security-Policy"].should_not contain "unsafe"
    headers["Cache-Control"].should eq "no-store"
    headers["X-Content-Type-Options"].should eq "nosniff"
  end

  describe "with two factors" do
    it "asks for a code before there is a session" do
      user = Factory.user
      secret, _ = enable_two_factor(user)
      browser = Browser.new
      path = browser.sign_in(user, path: "/sign-in?return_to=%2Fdevice").location.not_nil!
      path.should eq "/sign-in/code?return_to=%2Fdevice"
      browser.get("/").location.should eq "/sign-in"
      Authority::UserSession.query.count.should eq 0

      browser.submit(path, {"code" => "000000"}).location.should eq path
      browser.submit(path, {"code" => code(secret)}).location.should eq "/device"
      Authority::UserSession.query.first.not_nil!.amr.should eq ["pwd", "otp", "mfa"]
    end

    it "takes a code once, and a recovery code once" do
      user = Factory.user
      secret, recovery = enable_two_factor(user)
      recovery.size.should eq 10
      once = code(secret)
      [once, recovery.first].each do |given|
        first, second = Browser.new, Browser.new
        [first, second].each(&.sign_in(user))
        first.submit("/sign-in/code", {"code" => given}).location.should eq "/"
        second.submit("/sign-in/code", {"code" => given}).location.should eq "/sign-in/code"
      end
      Factory.events("mfa.recovery_code_used").size.should eq 1
    end

    it "stops guessing, in every browser at once" do
      user = Factory.user
      secret, _ = enable_two_factor(user) # one attempt
      9.times do
        browser = Browser.new
        browser.sign_in(user)
        browser.submit("/sign-in/code", {"code" => "000000"})
      end
      browser = Browser.new
      browser.sign_in(user)
      browser.submit("/sign-in/code", {"code" => code(secret)})
      browser.get("/sign-in/code").body.should contain "Too many attempts"
    end

    it "forgets a password that waits too long for its code" do
      with_fake_clock do |clock|
        user = Factory.user
        enable_two_factor(user)
        browser = Browser.new
        browser.sign_in(user)
        clock.advance(11.minutes)
        browser.get("/sign-in/code").location.should eq "/sign-in"
      end
    end

    it "never takes the secret from the browser, and shows it to nobody later" do
      user = Factory.user
      secret, recovery = enable_two_factor(user)
      row = Authority::Authenticator.find_by(user_id: user.id!).not_nil!
      row.sealed_secret.should_not contain secret
      Authority::RecoveryCode.query.all.map(&.code_digest).should_not contain recovery.first.delete('-')
      expect_raises(Authority::Conflict) { Authority::TwoFactor.new(user, Authority::Actor.user(user)).start }
    end
  end

  describe "with another provider" do
    it "makes an account only when that is allowed, and signs it in the next time" do
      FakeProvider.use do
        browser = Browser.new
        browser.with_github.location.should eq "/sign-in"
        browser.get("/sign-in").body.should contain "No account here"
        Authority::User.query.count.should eq 0

        Authority::Settings.change("social_sign_up", "true", Factory.actor(:super_admin))
        browser.with_github("/sign-in?return_to=%2Fdevice").location.should eq "/device"
        user = Authority::User.with_email("ada@example.com").not_nil!
        user.email_verified?.should be_true
        again = Browser.new
        again.with_github.location.should eq "/"
        again.get("/").body.should contain "ada@example.com"
      end
    end

    it "makes no account for an address the provider does not vouch for" do
      FakeProvider.use do |fake|
        Authority::Settings.change("social_sign_up", "true", Factory.actor(:super_admin))
        fake.verified = false
        browser = Browser.new
        browser.with_github.location.should eq "/sign-in"
        browser.get("/sign-in").body.should contain "does not say that ada@example.com is yours"
        Authority::User.with_email("ada@example.com").should be_nil
      end
    end

    it "never joins an account because the addresses match" do
      FakeProvider.use do |fake|
        Authority::Settings.change("social_sign_up", "true", Factory.actor(:super_admin))
        user = Factory.user(email: fake.email)
        [true, false].each do |verified|
          fake.verified = verified
          browser = Browser.new
          browser.with_github.location.should eq "/sign-in"
          browser.get("/").location.should eq "/sign-in"
        end
        Authority::Identity.where(user_id: user.id!).count.should eq 0
      end
    end

    it "is connected by the person who is signed in, and still asks for their code" do
      FakeProvider.use do
        user = Factory.user
        browser = Browser.new
        browser.sign_in(user)
        browser.with_github("/").location.should eq "/"
        browser.get("/").body.should contain "You can now sign in with GitHub"
        enable_two_factor(user)
        other = Browser.new
        other.with_github.location.should eq "/sign-in/code"
        other.get("/").location.should eq "/sign-in"

        thief = Browser.new
        thief.sign_in(Factory.user)
        thief.with_github("/")
        thief.get("/").body.should contain "connected to another account"
      end
    end

    it "refuses an answer this browser did not ask for" do
      FakeProvider.use do
        start = Browser.new
        away = start.get(start.submit("/sign-in", {"provider" => "github"}, "/sign-in/with").location.not_nil!).location.not_nil!
        victim = Browser.new
        victim.get("/sign-in")
        state = URI.parse(away).query_params["state"]
        [state, "forged"].each do |given|
          answer = victim.get("/oauth/social/github/callback?#{URI::Params.encode({"code" => "x", "state" => given})}")
          answer.location.should eq "/sign-in"
          answer.body.should be_empty
        end
        victim.get("/sign-in").body.should contain "did not work"
      end
    end

    it "takes an answer that is posted, as Apple's is, to where the cookie is sent" do
      answer = Browser.new.post("/oauth/social/apple/callback", form: {"code" => "a b", "state" => "s"})
      answer.status_code.should eq 303
      answer.location.should eq "/oauth/social/apple/callback?code=a+b&state=s"
    end

    it "does not hand an application a code from here" do
      FakeProvider.use do
        client, _ = Factory.client
        Browser.new.get("/oauth/social/github?client_id=#{client.id}").status_code.should eq 404
      end
    end
  end

  it "signs people in over https, with a cookie bound to this host" do
    config = Session.config
    key, secure = config.session_key, config.cookie_secure
    config.session_key, config.cookie_secure = "__Host-authority", true
    begin
      user = Factory.user
      browser = Browser.new
      cookies = browser.get("/sign-in").headers.get("Set-Cookie")
      cookies.should_not be_empty
      cookies.each do |cookie|
        cookie.should start_with("__Host-authority")
        cookie.downcase.should contain("; secure")
        cookie.downcase.should_not contain("domain=")
      end

      browser.sign_in(user)
      browser.api("GET", "/me").status_code.should eq(200)
    ensure
      config.session_key, config.cookie_secure = key, secure
    end
  end
end
