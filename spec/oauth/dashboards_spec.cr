require "../spec_helper"

# Somebody who may ask, somebody who may approve, and the command line of the first.
private class Scene
  getter asker : Authority::User = Factory.user
  getter approver : Authority::User = Factory.with_two_factor(Factory.user)
  getter target : Authority::DashboardTarget
  getter client : Authority::Client = Factory.dashboard_client
  @browser : Browser?
  @deployment : {Authority::Client, String}?

  def initialize
    @target = Factory.target([asker], [approver])
  end

  def browser : Browser
    @browser ||= Browser.of(asker)
  end

  # Types the code into the device page and asks.
  def ask(line : CommandLine, fields = {} of String => String) : Authority::DashboardRequest?
    page = browser.submit("/device", {"user_code" => line.user_code}, "/device")
    browser.submit_page(page, {"decision" => "ask", "reason" => "Checkout answers 500", "ticket" => "OPS-7", "minutes" => "30"}.merge(fields), "/device/access")
    Authority::DashboardRequest.query.order_by(id: :desc).first
  end

  def go_on(line : CommandLine)
    page = browser.submit("/device", {"user_code" => line.user_code}, "/device")
    browser.submit_page(page, {"decision" => "continue"}, "/device/access")
  end

  def approve(request : Authority::DashboardRequest, by : Authority::User = approver) : Nil
    Authority::DashboardAccess.new(Authority::Actor.user(by)).approve(request)
  end

  def refuse(request : Authority::DashboardRequest) : Nil
    Authority::DashboardAccess.new(Authority::Actor.user(approver)).refuse(request)
  end

  # A command line that was let in, its token and its request.
  def let_in : {CommandLine, String, Authority::DashboardRequest}
    line = CommandLine.new(client).start
    request = ask(line).not_nil!
    approve(request)
    {line, line.token, Authority::DashboardRequest.find!(request.id!)}
  end

  # What a deployment is told about *token*.
  def introspect(token : String) : JSON::Any
    deployment, secret = @deployment ||= Factory.client(scopes: ["openid"])
    form = {"token" => token, "client_id" => deployment.id!, "client_secret" => secret}
    JSON.parse(Browser.new.post("/oauth/introspect", form: form).body)
  end
end

private def error_of(answer) : String
  JSON.parse(answer.body)["error"].as_s
end

describe "the token of a remote dashboard" do
  it "comes only after somebody else approved, for one deployment, one key and the time that was given" do
    scene = Scene.new
    line = CommandLine.new(scene.client).start
    line.error.should eq "authorization_pending"
    request = scene.ask(line).not_nil!
    {request.reason, request.ticket, request.minutes, request.user_id}.should eq({"Checkout answers 500", "OPS-7", 30, scene.asker.id})
    line.error.should eq "authorization_pending"

    scene.approve(request)
    answer = line.poll
    {answer["token_type"], answer["refresh_token"]?}.should eq({"DPoP", nil})
    answer["expires_in"].as_i.should be_close(30.minutes.total_seconds, 5)

    told = scene.introspect(answer["access_token"].as_s)
    told["active"].should be_true
    {told["sub"], told["username"], told["scope"]}.should eq({scene.asker.id, scene.asker.email, "dashboard:observe"})
    (told["aud"].as_a? || [told["aud"]]).should eq [Factory::RESOURCE]
    told["cnf"]["jkt"].should eq line.thumbprint
    told["exp"].as_i64.should be_close(30.minutes.from_now.to_unix, 5)
    told["act"]?.should be_nil

    line.error.should_not be_nil # a code is good for one token
  end

  it "is asked for with a key, one deployment that is known, and nothing else" do
    scene = Scene.new
    line = CommandLine.new(scene.client)
    error_of(line.ask_for_code(proof: false)).should eq "invalid_dpop_proof"
    error_of(line.ask_for_code({"scope" => "dashboard:observe openid"})).should eq "invalid_scope"
    error_of(line.ask_for_code({"resource" => "https://unknown.example.com"})).should eq "invalid_target"
    ordinary, _ = Factory.client(confidential: false, grants: [Authority::Clients::DEVICE_GRANT], redirect_uris: [] of String)
    error_of(CommandLine.new(ordinary).ask_for_code).should eq "invalid_scope"
    Authority::DeviceCode.query.count.should eq 0
  end

  it "is not for another key or another deployment than the one that was approved" do
    scene = Scene.new
    Factory.target([scene.asker], [scene.approver], "ledger-staging", "https://ledger-staging.example.com")
    line = CommandLine.new(scene.client).start
    scene.approve(scene.ask(line).not_nil!)
    line.poll(proof: false)["access_token"]?.should be_nil

    line = CommandLine.new(scene.client, "https://ledger-staging.example.com").start
    scene.approve(scene.ask(line).not_nil!)
    line.poll({"resource" => Factory::RESOURCE})["error"].should eq "invalid_target"
  end

  it "is not given to who allows the device themselves, on the page for other devices" do
    scene = Scene.new
    line = CommandLine.new(scene.client).start
    page = scene.browser.submit("/device", {"user_code" => line.user_code}, "/device")
    page.body.should_not contain %(value="allow")
    scene.browser.submit_page(page, {"decision" => "allow"}, "/device/decision")
    line.error.should eq "authorization_pending"

    # and not when the row says so all the same
    Authority::Consents.grant(scene.asker, scene.client, ["dashboard:observe"], Authority::Actor.user(scene.asker))
    Authority::DeviceCode.query.update_all(approved_at: Time.utc, user_id: scene.asker.id!)
    line.poll["access_token"]?.should be_nil
  end

  it "cannot be had by an application that may do anything else" do
    clients = Authority::Clients.new(Authority::Actor.command_line)
    [["authorization_code"], [Authority::Clients::DEVICE_GRANT, "refresh_token"], ["client_credentials"]].each do |grants|
      input = Authority::Clients::Input.new("Notes", true, [Factory::APP], [] of String, grants, ["dashboard:observe"])
      expect_raises(Authority::Invalid) { clients.create(input) }
    end
  end

  it "stops counting when it is ended, the deployment is disabled or the person is taken off it" do
    ways = {
      ->(scene : Scene, request : Authority::DashboardRequest) { Authority::DashboardAccess.new(Authority::Actor.user(scene.asker)).revoke(request) },
      ->(scene : Scene, _request : Authority::DashboardRequest) { scene.target.disabled_at = Time.utc; scene.target.save!; nil },
      ->(scene : Scene, _request : Authority::DashboardRequest) { Authority::DashboardTargets.new(Authority::Actor.command_line).allow(scene.target, scene.asker, false, false) },
      ->(scene : Scene, _request : Authority::DashboardRequest) { Authority::User.where(id: scene.asker.id!).update_all(disabled_at: Time.utc); nil },
      ->(scene : Scene, _request : Authority::DashboardRequest) { Authority::Client.where(id: scene.client.id!).update_all(disabled_at: Time.utc); nil },
      ->(scene : Scene, _request : Authority::DashboardRequest) { scene.target.resource = "https://elsewhere.example.com"; scene.target.save!; nil },
      ->(_scene : Scene, request : Authority::DashboardRequest) { Authority::DashboardRequest.where(id: request.id!).update_all(ends_at: 1.second.ago); nil },
    }
    ways.each_with_index do |way, index|
      AuthorityDB.exec("TRUNCATE users, clients, dashboard_targets CASCADE")
      Authority::DashboardTargets.forget
      scene = Scene.new
      _, token, request = scene.let_in
      {index, scene.introspect(token)["active"]}.should eq({index, true})
      way.call(scene, request)
      {index, scene.introspect(token)["active"]}.should eq({index, false})
    end
  end

  it "is dropped for a new one when the command line connects again, without asking anybody" do
    scene = Scene.new
    _, old, request = scene.let_in
    # Tokens carry whole seconds
    Authority::DashboardRequest.where(id: request.id!).update_all(tokens_valid_from: 10.minutes.ago)
    again = CommandLine.new(scene.client).start
    sleep 1.1.seconds
    scene.go_on(again).location.should eq "/"
    token = again.token
    scene.introspect(token)["active"].should be_true
    scene.introspect(token)["exp"].as_i64.should be_close(request.ends_at.not_nil!.to_unix, 1)
    scene.introspect(old)["active"].should be_false
    Authority::DashboardRequest.query.count.should eq 1
  end

  it "tells the command line when it was refused, and lets it wait for longer than a code lives" do
    scene = Scene.new
    line = CommandLine.new(scene.client).start
    request = scene.ask(line).not_nil!
    expires_at = Authority::DeviceCode.query.first.not_nil!.expires_at
    expires_at.should be_close(4.hours.from_now, 5.seconds)
    scene.refuse(request)
    line.error.should eq "access_denied"
  end
end
