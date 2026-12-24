require "../spec_helper"

private READING = %w[applications_list applications_show audit_list overview_show permissions_list scopes_list sessions_list
  users_identities users_list users_show]
private CHANGING = %w[applications_disable users_end_sessions users_invite users_unlock]

private def requests(browser : Browser) : Array(JSON::Any)
  browser.api("GET", "/agent-requests").json["items"].as_a
end

private def waiting(browser : Browser) : JSON::Any
  eventually("a request") { requests(browser).find { |one| one["status"] == "waiting" } }
end

private def decide(browser : Browser, request : JSON::Any, word : String, note = "")
  browser.api("POST", "/agent-requests/#{request["id"]}/#{word}", {note: note})
end

private def ended(browser : Browser, request : JSON::Any) : JSON::Any
  eventually("the end of #{request["tool"]}") do
    requests(browser).find { |one| one["id"] == request["id"] && !{"queued", "waiting", "running"}.includes?(one["status"].as_s) }
  end
end

describe "agents" do
  describe "tokens" do
    it "are made by a person for themselves, with their password, and shown once" do
      browser = Browser.of(:viewer)
      wrong = browser.api("POST", "/me/agent-tokens", {name: "Helper", password: "wrong"})
      wrong.status_code.should be >= 400
      Authority::AgentToken.query.count.should eq 0

      made = browser.api("POST", "/me/agent-tokens", {name: "Helper", access: "read", days: 7, password: Factory::PASSWORD})
      made.status_code.should eq 201
      secret = made.json["secret"].as_s
      secret.should start_with "agt_"
      listed = browser.api("GET", "/agent-tokens")
      listed.json["items"][0]["name"].should eq "Helper"
      listed.body.should_not contain secret
      Authority::AgentToken.query.first!.token_digest.should_not contain secret
      Factory.events("agent_token.create").last.outcome.should eq "ok"
    end

    it "are for people of the console, within limits" do
      Browser.of(:user).api("POST", "/me/agent-tokens", {name: "Helper", password: Factory::PASSWORD}).status_code.should eq 403
      browser = Browser.of(:viewer)
      [{name: "", access: "read", days: 1}, {name: "A", access: "all", days: 1}, {name: "A", access: "read", days: 366}].each do |input|
        browser.api("POST", "/me/agent-tokens", input.merge({password: Factory::PASSWORD})).status_code.should eq 422
      end
    end

    it "are revoked by their owner, or by an administrator who manages the owner" do
      owner = Factory.user(:super_admin)
      token, _ = McpAgent.token(owner)
      Browser.of(:admin).api("DELETE", "/agent-tokens/#{token.id}").status_code.should eq 403
      Browser.of(:viewer).api("DELETE", "/me/agent-tokens/#{token.id}").status_code.should eq 404
      Browser.of(owner).api("DELETE", "/me/agent-tokens/#{token.id}").status_code.should eq 204
      Authority::AgentToken.find!(token.id!).revoked_at.should_not be_nil

      token, _ = McpAgent.token(Factory.user(:viewer))
      Browser.of(:admin).api("DELETE", "/agent-tokens/#{token.id}").status_code.should eq 204
    end
  end

  describe "at /mcp" do
    it "are let in with a token only, never with a cookie" do
      browser = Browser.of(:admin)
      browser.client.request("POST", "/mcp", headers: HTTP::Headers{"Content-Type" => "application/json"}, body: "{}").status_code.should eq 401
      McpAgent.new("agt_#{"a" * 43}").send("tools/list").status_code.should eq 401
      McpAgent.new(nil).send("tools/list").status_code.should eq 401
    end

    it "are offered these tools and no others" do
      McpAgent.of(Factory.user(:viewer)).tools.should eq (READING + CHANGING).sort
    end

    it "see what their person sees, with the role of now" do
      viewer = Factory.user(:viewer)
      agent = McpAgent.of(viewer)
      agent.call("users_show", {id: viewer.id})["structuredContent"]["email"].should eq viewer.email
      (READING - %w[applications_show users_identities users_show]).each do |tool|
        agent.call(tool)["isError"]?.should_not eq(true), tool
      end
      viewer.update_columns(role: "user")
      agent.call("users_list")["isError"].should eq true
    end

    it "are stopped by what stops their person or their token" do
      changes = {
        "disabled"     => ->(user : Authority::User) { Authority::Accounts.new(Authority::Actor.command_line).disable(user); nil },
        "new password" => ->(user : Authority::User) { Authority::Accounts.new(Authority::Actor.command_line).set_password(user, "another long password"); nil },
        "revoked"      => ->(user : Authority::User) { Authority::AgentToken.where(user_id: user.id!).update_all(revoked_at: Azu::Clock.now); nil },
        "expired"      => ->(user : Authority::User) { Authority::AgentToken.where(user_id: user.id!).update_all(expires_at: Azu::Clock.now - 1.second); nil },
      }
      changes.each do |why, change|
        user = Factory.user(:viewer)
        agent = McpAgent.of(user)
        agent.send("tools/list").status_code.should eq(200), why
        change.call(user)
        agent.send("tools/list").status_code.should eq(401), why
      end
    end

    it "are held to the second factor this server asks of their person" do
      agent = McpAgent.of(Factory.user(:viewer))
      Authority::Settings.change("two_factor_console", "true", Factory.actor(:super_admin))
      agent.call("users_list")["isError"].should eq true
    end

    it "are refused outside the tools, whatever the role" do
      caller = Authority::API::AgentCaller.of(McpAgent.token(Factory.user(:super_admin), :write)[1]).not_nil!
      caller.roles.to_a.should eq ["admin"]
      site = Azu::App.default
      refused = 0
      Authority::API.app.router.route_table.each do |route|
        next if route.requires.try(&.delegation)
        response = HTTP::Server::Response.new(IO::Memory.new)
        context = HTTP::Server::Context.new(HTTP::Request.new(route.method.to_s.upcase, route.pattern.gsub(/:\w+/, "x")), response)
        context.principal = caller
        Azu.with_config(Authority::API.app.config) { site.router.process(context) } rescue nil
        response.status_code.should eq(403), "#{route.method} #{route.pattern}"
        refused += 1
      end
      refused.should be > 30
    end

    it "count against a limit of their own" do
      agent = McpAgent.of(Factory.user(:viewer))
      statuses = Array.new(122) { agent.send("ping").status_code }
      statuses.first.should eq 200
      statuses.last.should eq 429
    end
  end

  describe "changes" do
    it "wait for a person, then are made by the worker as the agent" do
      owner, locked = Factory.user(:admin), Factory.user
      locked.update_columns(locked_until: Azu::Clock.now + 1.hour)
      agent, browser = McpAgent.of(owner, :write), Browser.of(:admin)
      with_worker do
        2.times do
          answer = agent.call("users_unlock", {id: locked.id})
          answer["isError"].should eq true
          answer["content"][0]["text"].as_s.should contain "a person's approval"
        end
        asked = waiting(browser)
        requests(browser).size.should eq 1 # the same call twice asks once
        asked["tool"].should eq "users_unlock"
        asked["arguments"]["id"].should eq locked.id
        asked["user"]["id"].should eq owner.id
        asked["target"]["name"].should eq locked.email
        Authority::User.find!(locked.id!).locked?.should be_true

        decide(Browser.of(:viewer), asked, "allow").status_code.should eq 403
        decide(browser, asked, "allow", "Fine").status_code.should eq 204
        ended(browser, asked)["status"].should eq "done"
        Authority::User.find!(locked.id!).locked?.should be_false
        decide(browser, asked, "allow").status_code.should eq 409
      end
      event = Factory.events("user.unlock").last
      event.actor_id.should eq owner.id
      event.agent_name.should eq "Helper"
      allowed = Factory.events("agent_request.allow").first
      allowed.agent_id.should be_nil
      allowed.detail.not_nil!["arguments"]["id"].should eq locked.id
    end

    it "do not happen when a person declines, or when the token was revoked meanwhile" do
      owner, browser = Factory.user(:admin), Browser.of(:admin)
      token, text = McpAgent.token(owner, :write)
      agent = McpAgent.new(text)
      with_worker do
        agent.call("users_invite", {email: "first@example.com", name: "First"})
        asked = waiting(browser)
        decide(browser, asked, "decline", "Not now").status_code.should eq 204
        over = ended(browser, asked)
        over["status"].should eq "declined"
        over["note"].should eq "Not now"

        agent.call("users_invite", {email: "second@example.com", name: "Second"})
        asked = waiting(browser)
        Authority::AgentTokens.new(Authority::Actor.user(owner)).revoke(token)
        decide(browser, asked, "allow").status_code.should eq 204
        ended(browser, asked)["status"].should eq "failed"
      end
      Authority::User.with_email("first@example.com").should be_nil
      Authority::User.with_email("second@example.com").should be_nil
    end

    it "never hand out a role" do
      browser = Browser.of(:admin)
      agent = McpAgent.of(Factory.user(:admin), :write)
      with_worker do
        agent.call("users_invite", {email: "boss@example.com", name: "Boss", role: "admin"})
        asked = waiting(browser)
        decide(browser, asked, "allow").status_code.should eq 204
        ended(browser, asked)["status"].should eq "failed"
      end
      Authority::User.with_email("boss@example.com").should be_nil
    end

    it "are not even asked for with a token that reads, or for a person who may not make them" do
      Azu::Runs.store = JoobQPro::Workflows::Store.new
      {McpAgent.of(Factory.user(:admin), :read), McpAgent.of(Factory.user(:viewer), :write)}.each do |agent|
        agent.send("tools/call", {name: "users_unlock", arguments: {id: "x"}}).body.should contain "may only read"
      end
      requests(Browser.of(:viewer)).should be_empty
    end

    it "may be a few at a time only, also for a client that knows tasks" do
      Azu::Runs.store = JoobQPro::Workflows::Store.new
      agent = McpAgent.of(Factory.user(:admin), :write)
      call = ->(tries : Int32) { agent.send("tools/call", {name: "users_unlock", arguments: {id: "x#{tries}"}, task: {ttl: 60_000}}) }
      Authority::AgentRequests::MAX_WAITING.times { |tries| call.call(tries).json["result"]["task"]["status"].should eq "working" }
      call.call(99).body.should contain "wait for a person already"
      reader = McpAgent.of(Factory.user(:admin), :read)
      reader.send("tools/call", {name: "users_unlock", arguments: {id: "x"}, task: {ttl: 60_000}}).body.should contain "may only read"
    end
  end
end
