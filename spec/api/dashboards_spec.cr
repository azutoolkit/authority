require "../spec_helper"

private def waiting(asker : Authority::User, client : Authority::Client = Factory.dashboard_client) : Authority::DashboardRequest
  line = CommandLine.new(client).start
  browser = Browser.of(asker)
  page = browser.submit("/device", {"user_code" => line.user_code}, "/device")
  browser.submit_page(page, {"decision" => "ask", "reason" => "Checkout answers 500", "minutes" => "30"}, "/device/access")
  Authority::DashboardRequest.query.order_by(id: :desc).first.not_nil!
end

private def requests(browser : Browser) : Array(JSON::Any)
  browser.api("GET", "/dashboard-requests").json["items"].as_a
end

describe "the API for looks at production" do
  it "lets an ordinary user the deployment names decide, with their password" do
    asker, approver = Factory.user, Factory.user
    Factory.target([asker], [approver])
    request = waiting(asker)
    browser = Browser.of(approver)

    item = requests(browser).first
    {item["user"]["name"], item["target"]["name"], item["reason"], item["status"], item["can_decide"]}
      .should eq({asker.email, "ledger-production", "Checkout answers 500", "waiting", true})
    path = "/dashboard-requests/#{request.id}/approve"
    browser.api("POST", path, {password: "not the password"}).status_code.should eq 403
    refused = browser.api("POST", path, {password: Factory::PASSWORD})
    {refused.status_code, refused.body.includes?("two-factor")}.should eq({403, true})
    requests(browser).first["status"].should eq "waiting"
    secret = browser.api("POST", "/me/two-factor", {password: Factory::PASSWORD}).json["secret"].as_s
    browser.api("POST", "/me/two-factor/confirm", {code: Factory.app_code(secret)}).status_code.should eq 200
    browser.api("POST", path, {password: Factory::PASSWORD, note: "Go ahead"}).status_code.should eq 204
    item = requests(browser).first
    {item["status"], item["decided_by"]["name"], item["note"], item["can_decide"], item["can_revoke"]}.should eq({"active", approver.email, "Go ahead", false, true})
    browser.api("POST", path, {password: Factory::PASSWORD}).status_code.should eq 409

    # the one who asked sees it, cannot decide, and may end it
    own = requests(mine = Browser.of(asker)).first
    {own["can_decide"], own["can_revoke"]}.should eq({false, true})
    mine.api("POST", path, {password: Factory::PASSWORD}).status_code.should eq 403
    mine.api("POST", "/dashboard-requests/#{request.id}/revoke").status_code.should eq 204
  end

  it "shows a request to nobody it does not concern" do
    asker = Factory.user
    Factory.target([asker], [Factory.user])
    request = waiting(asker)
    stranger = Browser.of(:user)
    requests(stranger).should be_empty
    %w[approve refuse revoke].each do |action|
      stranger.api("POST", "/dashboard-requests/#{request.id}/#{action}", {password: Factory::PASSWORD}).status_code.should eq 404
    end
    requests(Browser.of(:viewer)).size.should eq 1
    stranger.api("GET", "/dashboard-targets").status_code.should eq 403
  end

  it "keeps deployments to super admins" do
    admin = Browser.of(:admin)
    input = {name: "ledger-production", resource: Factory::RESOURCE, max_minutes: 60, enabled: true}
    admin.api("POST", "/dashboard-targets", input).status_code.should eq 403

    boss, person = Browser.of(:super_admin), Factory.user
    made = boss.api("POST", "/dashboard-targets", input)
    made.status_code.should eq 201
    path = "/dashboard-targets/#{made.json["id"].as_s}"
    member = boss.api("PUT", "#{path}/members", {email: person.email, may_ask: true, may_approve: true})
    member.json["members"][0]["user"]["id"].should eq person.id
    admin.api("PUT", "#{path}/members", {email: person.email, may_ask: false}).status_code.should eq 403
    boss.api("PUT", "#{path}/members", {email: "nobody@example.com", may_ask: true}).status_code.should eq 422
    boss.api("PUT", path, input.merge({resource: "http://ledger.example.com"})).status_code.should eq 422
    boss.api("PUT", path, input.merge({enabled: false})).json["enabled"].should be_false
    boss.api("PUT", "#{path}/members", {email: person.email}).json["members"].as_a.should be_empty
    admin.api("DELETE", path).status_code.should eq 403
    boss.api("DELETE", path).status_code.should eq 204
    Browser.of(:viewer).api("GET", "/dashboard-targets").json["items"].as_a.should be_empty
  end
end
