require "../spec_helper"

private def params_of(location : String?) : URI::Params
  URI::Params.parse(URI.parse(location.not_nil!).query.to_s)
end

private def token(fields : Hash(String, String), headers = HTTP::Headers.new)
  Browser.new.post("/oauth/token", form: fields, headers: headers)
end

private def json(response) : JSON::Any
  JSON.parse(response.body)
end

# Signs *user* in, allows *client* and returns the code it got.
private def code_for(user, client, browser = Browser.new, extra = {} of String => String) : String
  browser.sign_in(user, path: "/sign-in?again=true")
  page = browser.get(Factory.authorize_path(client, extra))
  allowed = page.status_code == 302 ? page : browser.submit_page(page, {"decision" => "approve"})
  allowed.status_code.should eq 302
  params_of(allowed.location)["code"]
end

private def exchange(client, secret : String?, code : String, verifier = Factory::VERIFIER)
  fields = {"grant_type" => "authorization_code", "code" => code, "redirect_uri" => Factory::APP,
            "client_id" => client.id!, "code_verifier" => verifier}
  fields["client_secret"] = secret if secret
  token(fields)
end

private def refresh(client, secret : String?, refresh_token : String)
  fields = {"grant_type" => "refresh_token", "refresh_token" => refresh_token, "client_id" => client.id!}
  fields["client_secret"] = secret if secret
  token(fields)
end

private def userinfo(access_token : String)
  Browser.new.get("/oauth/userinfo", headers: HTTP::Headers{"Authorization" => "Bearer #{access_token}"})
end

private def introspect(client, secret : String, access_token : String) : JSON::Any
  json(Browser.new.post("/oauth/introspect", form: {"token" => access_token, "client_id" => client.id!, "client_secret" => secret}))
end

describe "OAuth" do
  describe "signing in for an application" do
    it "goes from sign-in to consent to the application and back" do
      user = Factory.user
      client, secret = Factory.client
      browser = Browser.new

      asked = browser.get(Factory.authorize_path(client))
      asked.status_code.should eq 302
      sign_in = asked.location.not_nil!
      sign_in.should start_with "/sign-in?return_to="

      back = browser.sign_in(user, path: sign_in)
      back.status_code.should eq 303
      back.location.should eq Factory.authorize_path(client)

      page = browser.get(back.location.not_nil!)
      page.body.should contain "Notes"
      page.body.should contain "app.example.com"
      allowed = browser.submit_page(page, {"decision" => "approve"})
      returned = params_of(allowed.location)
      returned["state"].should eq "st4te"

      tokens = json(exchange(client, secret, returned["code"]))
      claims, header = JWT.decode(tokens["id_token"].as_s, Authority::SigningKeys.ring.public_pems.first_value, JWT::Algorithm::RS256)
      claims["sub"].should eq user.id
      claims["iss"].should eq Authority::PublicAddress.to_s
      claims["aud"].should eq client.id
      published = json(Browser.new.get("/.well-known/jwks.json"))["keys"].as_a.map(&.["kid"])
      published.should contain header["kid"]

      who = json(userinfo(tokens["access_token"].as_s))
      who["sub"].should eq user.id
      who["email"].should eq user.email
    end

    it "tells the application when the person refuses, and records nothing" do
      user = Factory.user
      client, _ = Factory.client
      browser = Browser.new
      browser.sign_in(user)
      refused = browser.submit(Factory.authorize_path(client), {"decision" => "deny"})
      params_of(refused.location)["error"].should eq "access_denied"
      Authority::Consents.of(user).should be_empty
    end

    it "remembers what was allowed, and asks again for more or on request" do
      user = Factory.user
      client, _ = Factory.client
      browser = Browser.new
      code_for(user, client, browser)

      again = browser.get(Factory.authorize_path(client))
      again.status_code.should eq 302
      params_of(again.location)["code"].should_not be_empty

      browser.get(Factory.authorize_path(client, {"scope" => "openid email profile"})).status_code.should eq 200
      browser.get(Factory.authorize_path(client, {"prompt" => "consent"})).status_code.should eq 200
    end

    it "always asks for an application on the person's own machine" do
      user = Factory.user
      client, _ = Factory.client(confidential: false, redirect_uris: ["http://127.0.0.1/callback"])
      browser = Browser.new
      code_for(user, client, browser)
      browser.get(Factory.authorize_path(client)).status_code.should eq 200
    end

    it "answers prompt=none without a page" do
      user = Factory.user
      client, _ = Factory.client
      browser = Browser.new
      path = Factory.authorize_path(client, {"prompt" => "none"})
      params_of(browser.get(path).location)["error"].should eq "login_required"
      browser.sign_in(user)
      params_of(browser.get(path).location)["error"].should eq "consent_required"
      code_for(user, client, browser)
      params_of(browser.get(path).location)["code"].should_not be_empty
    end

    it "asks to sign in again for prompt=login, once" do
      user = Factory.user
      client, _ = Factory.client
      browser = Browser.new
      browser.sign_in(user)
      page = browser.get(Factory.authorize_path(client, {"prompt" => "login"})).location.not_nil!
      page.should start_with "/sign-in?again=true"
      back = browser.sign_in(user, path: page).location.not_nil!
      back.should_not contain "prompt"
      browser.get(back).status_code.should eq 200
    end

    it "shows an error, and never redirects, for an address that is not registered" do
      client, _ = Factory.client
      browser = Browser.new
      browser.sign_in(Factory.user)
      {"https://evil.example.com/callback", "#{Factory::APP}/../evil", "#{Factory::APP}?x=1"}.each do |address|
        {"consent", "none"}.each do |prompt|
          answer = browser.get(Factory.authorize_path(client, {"redirect_uri" => address, "prompt" => prompt}))
          answer.status_code.should be >= 400
          answer.location.should be_nil
        end
      end
    end

    it "refuses a request without PKCE, or with the plain method" do
      client, _ = Factory.client
      browser = Browser.new
      browser.sign_in(Factory.user)
      [{"code_challenge" => "", "code_challenge_method" => ""}, {"code_challenge_method" => "plain"}].each do |extra|
        answer = browser.get(Factory.authorize_path(client, extra))
        code = answer.location.try { |location| params_of(location)["code"]? }
        code.should be_nil
        answer.body.should_not contain "consent_token"
      end
    end

    it "sends someone whose address is not confirmed to confirm it" do
      user = Factory.user
      user.update_columns(email_verified_at: nil)
      client, _ = Factory.client
      browser = Browser.new
      browser.sign_in(user)
      browser.get(Factory.authorize_path(client)).location.not_nil!.should start_with "/verify-email?return_to="
    end

    it "does not take a decision from another site" do
      user = Factory.user
      client, _ = Factory.client
      browser = Browser.new
      browser.sign_in(user)
      answer = browser.post("/oauth/authorize", form: {"decision" => "approve", "consent_token" => "forged"})
      answer.status_code.should be >= 400
      Authority::Consents.of(user).should be_empty
    end
  end

  describe "tokens" do
    it "exchanges a code once, for the application and verifier it belongs to" do
      user = Factory.user
      client, secret = Factory.client
      other, other_secret = Factory.client
      browser = Browser.new
      code = code_for(user, client, browser)
      exchange(client, "wrong", code).status_code.should eq 401
      exchange(client, secret, code, "another-verifier-that-is-also-long-enough-0123456789").status_code.should eq 401

      code = params_of(browser.get(Factory.authorize_path(client)).location)["code"]
      exchange(other, other_secret, code).status_code.should be >= 400

      code = params_of(browser.get(Factory.authorize_path(client)).location)["code"]
      exchange(client, secret, code).status_code.should eq 200
      exchange(client, secret, code).status_code.should eq 400
    end

    it "gives a code to one of many that ask at the same moment" do
      client, secret = Factory.client
      code = code_for(Factory.user, client)
      answers = Channel(Int32).new
      8.times { spawn { answers.send(exchange(client, secret, code).status_code) } }
      Array.new(8) { answers.receive }.count(200).should eq 1
    end

    it "gives out a new refresh token each time, and ends the family when an old one is used" do
      client, secret = Factory.client
      first = json(exchange(client, secret, code_for(Factory.user, client)))["refresh_token"].as_s
      second = json(refresh(client, secret, first))["refresh_token"].as_s
      second.should_not eq first
      refused = refresh(client, secret, first)
      refused.status_code.should eq 400
      json(refused)["error"].should eq "invalid_grant" # what tells an application to ask for a new sign-in
      refresh(client, secret, second).status_code.should eq 400
    end

    it "lets a public client in without a secret, and nobody pretend to be one" do
      user = Factory.user
      client, _ = Factory.client(confidential: false)
      tokens = json(exchange(client, nil, code_for(user, client)))
      refresh(client, nil, tokens["refresh_token"].as_s).status_code.should eq 200

      confidential, _ = Factory.client
      exchange(confidential, nil, code_for(user, confidential)).status_code.should be >= 400
      exchange(confidential, "", code_for(user, confidential)).status_code.should be >= 400
    end

    it "stops at once when the person changes their password, takes the permission back or is disabled" do
      client, secret = Factory.client
      admin = Factory.actor(:super_admin)
      endings = {
        ->(user : Authority::User) { Authority::Accounts.new(Authority::Actor.user(user)).set_password(user, "another good password"); nil },
        ->(user : Authority::User) { Authority::Consents.revoke(Authority::Consents.of(user).first, Authority::Actor.user(user)); nil },
        ->(user : Authority::User) { Authority::Accounts.new(admin).disable(user); nil },
      }
      endings.each do |ending|
        user = Factory.user
        tokens = json(exchange(client, secret, code_for(user, client)))
        access, renew = tokens["access_token"].as_s, tokens["refresh_token"].as_s
        userinfo(access).status_code.should eq 200
        introspect(client, secret, access)["active"].should be_true

        sleep 1.1.seconds # tokens carry whole seconds
        ending.call(user)
        userinfo(access).status_code.should eq 401
        introspect(client, secret, access)["active"].should be_false
        refresh(client, secret, renew).status_code.should eq 400
      end
    end

    it "does not come back when the account or the application is enabled again" do
      admin = Factory.actor(:super_admin)
      grants = Array.new(2) do
        user = Factory.user
        client, secret = Factory.client
        {user, client, secret, json(exchange(client, secret, code_for(user, client)))}
      end
      grants.each { |_, _, _, tokens| userinfo(tokens["access_token"].as_s).status_code.should eq 200 }
      sleep 1.1.seconds # tokens carry whole seconds

      accounts, clients = Authority::Accounts.new(admin), Authority::Clients.new(admin)
      accounts.enable(accounts.disable(grants[0][0]))
      clients.enable(clients.disable(grants[1][1]))
      grants.each do |_, client, secret, tokens|
        userinfo(tokens["access_token"].as_s).status_code.should eq 401
        refresh(client, secret, tokens["refresh_token"].as_s).status_code.should eq 400
      end
    end

    it "revokes" do
      client, secret = Factory.client
      access = json(exchange(client, secret, code_for(Factory.user, client)))["access_token"].as_s
      answer = Browser.new.post("/oauth/revoke", form: {"token" => access, "client_id" => client.id!, "client_secret" => secret})
      answer.status_code.should eq 200
      introspect(client, secret, access)["active"].should be_false
      userinfo(access).status_code.should eq 401
    end

    it "gives an application a token of its own, without a refresh token" do
      client, secret = Factory.client(grants: ["client_credentials"], redirect_uris: [] of String)
      answer = token({"grant_type" => "client_credentials", "client_id" => client.id!, "client_secret" => secret, "scope" => "email"})
      tokens = json(answer)
      tokens["refresh_token"]?.should be_nil
      introspect(client, secret, tokens["access_token"].as_s)["active"].should be_true
      Authority::Clients.new(Authority::Actor.command_line).disable(client)
      Authority::OAuth::Standing.good?(tokens["access_token"].as_s).should be_false
    end

    it "keeps an old secret for the time that was asked, and no longer" do
      client, old = Factory.client(grants: ["client_credentials"], redirect_uris: [] of String)
      ask = ->(secret : String) { token({"grant_type" => "client_credentials", "client_id" => client.id!, "client_secret" => secret, "scope" => "email"}).status_code }
      clients = Authority::Clients.new(Authority::Actor.command_line)
      second = clients.rotate_secret(client, 1.hour)
      {ask.call(old), ask.call(second)}.should eq({200, 200})
      third = clients.rotate_secret(client)
      {ask.call(old), ask.call(second), ask.call(third)}.should eq({401, 401, 200})
      # The digest in the database is worth nothing as a secret
      ask.call(client.secret_digest.not_nil!).should eq 401
    end

    it "has no password or implicit grant" do
      client, secret = Factory.client
      user = Factory.user
      answer = token({"grant_type" => "password", "username" => user.email, "password" => Factory::PASSWORD, "client_id" => client.id!, "client_secret" => secret})
      answer.status_code.should eq 400
      browser = Browser.new
      browser.sign_in(user)
      answer = browser.get(Factory.authorize_path(client, {"response_type" => "token"}))
      (answer.location || "").should_not contain "access_token"
    end

    it "does not let a public client ask about tokens" do
      client, _ = Factory.client(confidential: false)
      Browser.new.post("/oauth/introspect", form: {"token" => "x", "client_id" => client.id!}).status_code.should eq 401
    end
  end

  describe "pushed authorization requests" do
    it "takes the request from the application and the person with its address" do
      user = Factory.user
      client, secret = Factory.client
      fields = URI::Params.parse(URI.parse(Factory.authorize_path(client)).query.not_nil!).to_h
      pushed = Browser.new.post("/oauth/par", form: fields.merge({"client_secret" => secret}))
      pushed.status_code.should eq 201
      browser = Browser.new
      browser.sign_in(user)
      path = "/oauth/authorize?#{URI::Params.encode({"client_id" => client.id!, "request_uri" => json(pushed)["request_uri"].as_s})}"
      allowed = browser.submit(path, {"decision" => "approve"})
      exchange(client, secret, params_of(allowed.location)["code"]).status_code.should eq 200
    end
  end

  describe "a pushed request with prompt" do
    push = ->(client : Authority::Client, secret : String, prompt : String) do
      fields = URI::Params.parse(URI.parse(Factory.authorize_path(client, {"prompt" => prompt})).query.not_nil!).to_h
      pushed = Browser.new.post("/oauth/par", form: fields.merge({"client_secret" => secret}))
      "/oauth/authorize?#{URI::Params.encode({"client_id" => client.id!, "request_uri" => json(pushed)["request_uri"].as_s})}"
    end

    it "asks to sign in again, once" do
      with_fake_clock do |clock|
        user = Factory.user
        client, secret = Factory.client
        browser = Browser.new
        browser.sign_in(user)
        clock.advance(5.seconds)
        page = browser.get(push.call(client, secret, "login")).location.not_nil!
        page.should start_with "/sign-in?again=true"
        clock.advance(5.seconds)
        back = browser.sign_in(user, path: page).location.not_nil!
        browser.get(back).status_code.should eq 200
      end
    end

    it "asks for consent again, and answers none without a page" do
      user = Factory.user
      client, secret = Factory.client
      browser = Browser.new
      code_for(user, client, browser)
      browser.get(push.call(client, secret, "consent")).status_code.should eq 200
      params_of(browser.get(push.call(client, secret, "none")).location)["code"].should_not be_empty
      params_of(Browser.new.get(push.call(client, secret, "none")).location)["error"].should eq "login_required"
    end
  end

  describe "a signed answer (JARM)" do
    %w[query.jwt fragment.jwt form_post.jwt].each do |mode|
      it "comes with the consent it stands for in #{mode}" do
        user = Factory.user
        client, _ = Factory.client
        browser = Browser.new
        browser.sign_in(user)
        browser.submit(Factory.authorize_path(client, {"response_mode" => mode}), {"decision" => "approve"}).status_code.should be < 400
        Authority::Consents.of(user).size.should eq 1
      end
    end
  end

  describe "devices" do
    grant = "urn:ietf:params:oauth:grant-type:device_code"

    it "waits for a person who is signed in" do
      user = Factory.user
      client, _ = Factory.client(confidential: false, grants: [grant], redirect_uris: [] of String)
      started = json(Browser.new.post("/oauth/device/code", form: {"client_id" => client.id!, "scope" => "openid email"}))
      poll = -> { token({"grant_type" => grant, "device_code" => started["device_code"].as_s, "client_id" => client.id!}) }
      json(poll.call)["error"].should eq "authorization_pending"

      # 1.4.5 took the approval from anybody
      stranger = Browser.new
      stranger.get("/device").location.should eq "/sign-in?return_to=%2Fdevice"
      stranger.post("/device/decision", form: {"user_code" => started["user_code"].as_s, "decision" => "allow"}).status_code.should eq 403
      Authority::DeviceCode.query.first.not_nil!.approved_at.should be_nil

      browser = Browser.new
      browser.sign_in(user)
      page = browser.submit("/device", {"user_code" => started["user_code"].as_s.downcase}, "/device")
      page.body.should contain "Notes"
      browser.submit_page(page, {"decision" => "allow"}).location.should eq "/"

      # The device may not ask again sooner than it was told to
      Authority::DeviceCode.query.update_all(last_polled_at: 1.minute.ago)
      tokens = json(poll.call)
      json(userinfo(tokens["access_token"].as_s))["sub"].should eq user.id
      Authority::DeviceCode.query.update_all(last_polled_at: 1.minute.ago)
      poll.call.status_code.should eq 400
    end

    it "are only for applications registered for them" do
      user = Factory.user
      client, _ = Factory.client(confidential: false)
      refused = Browser.new.post("/oauth/device/code", form: {"client_id" => client.id!, "scope" => "openid"})
      refused.status_code.should eq 400
      json(refused)["error"].should eq "unauthorized_client"

      # A code that is there all the same, as after the grant was taken away
      device_code = "left over"
      Authority::DeviceCode.new(client.id!, Authority::Digests.of(device_code), "BCDF-GHJK", "openid", 5, 10.minutes.from_now).save!
      browser = Browser.new
      browser.sign_in(user)
      browser.submit("/device", {"user_code" => "BCDF-GHJK"}, "/device").body.should_not contain "Notes"
      Authority::DeviceCode.query.update_all(approved_at: Time.utc, user_id: user.id!)
      Authority::Consents.grant(user, client, ["openid"], Authority::Actor.user(user))
      token({"grant_type" => grant, "device_code" => device_code, "client_id" => client.id!}).status_code.should eq 400
    end

    it "limits how many codes a person may try" do
      browser = Browser.new
      browser.sign_in(Factory.user)
      10.times { browser.submit("/device", {"user_code" => "BCDF-GHJK"}, "/device") }
      browser.submit("/device", {"user_code" => "BCDF-GHJK"}, "/device")
      browser.get("/device").body.should contain "Too many attempts"
    end
  end

  describe "signing out" do
    it "is offered to applications, which get the person back" do
      user = Factory.user
      client, secret = Factory.client
      browser = Browser.new
      id_token = json(exchange(client, secret, code_for(user, client, browser)))["id_token"].as_s
      path = "/oauth/logout?#{URI::Params.encode({"id_token_hint" => id_token, "post_logout_redirect_uri" => "https://app.example.com/bye", "state" => "s1"})}"
      browser.get(path).location.should eq "https://app.example.com/bye?state=s1"
      browser.get("/").location.should eq "/sign-in"
    end

    it "takes no other token for an ID token" do
      user = Factory.user
      client, secret = Factory.client
      browser = Browser.new
      tokens = json(exchange(client, secret, code_for(user, client, browser)))
      %w[access_token refresh_token].each do |kind|
        browser.get("/oauth/logout?#{URI::Params.encode({"id_token_hint" => tokens[kind].as_s})}").status_code.should eq 200
      end
      browser.get("/").status_code.should eq 200
    end

    it "asks when the request proves nothing, and goes to no other address" do
      browser = Browser.new
      browser.sign_in(Factory.user)
      client, _ = Factory.client
      path = "/oauth/logout?#{URI::Params.encode({"client_id" => client.id!, "post_logout_redirect_uri" => "https://evil.example.com/"})}"
      page = browser.get(path)
      page.status_code.should eq 200
      browser.submit_page(page, {} of String => String).location.should eq "/sign-in"
    end
  end

  it "describes what is really there" do
    answer = Browser.new.get("/.well-known/openid-configuration", headers: HTTP::Headers{"Origin" => "https://spa.example.com"})
    answer.headers["Access-Control-Allow-Origin"].should eq "*"
    answer.headers["Access-Control-Allow-Credentials"]?.should be_nil
    document = json(answer)
    document["issuer"].should eq Authority::PublicAddress.to_s
    document["end_session_endpoint"].as_s.should end_with "/oauth/logout"
    document["code_challenge_methods_supported"].should eq ["S256"]
    document["registration_endpoint"]?.should be_nil
  end

  it "has no open registration, and none of Authly's other pages" do
    {"/oauth/register", "/register", "/introspect", "/revoke", "/oauth/challenge"}.each do |path|
      {403, 404}.should contain Browser.new.post(path, json: {redirect_uris: [Factory::APP]}).status_code
    end
  end
end
