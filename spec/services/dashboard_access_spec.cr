require "../spec_helper"

private def access(user : Authority::User) : Authority::DashboardAccess
  Authority::DashboardAccess.new(Authority::Actor.user(user))
end

private def device(client : Authority::Client, resource : String = Factory::RESOURCE) : Authority::DeviceCode
  row = Authority::DeviceCode.new(client.id!, Random::Secure.hex(8), Random::Secure.hex(4).upcase, "dashboard:observe", 5, 15.minutes.from_now)
  row.resource = resource
  row.save!
  row
end

private def ask(user : Authority::User, client : Authority::Client, reason = "Checkout answers 500", minutes = 60) : Authority::DashboardRequest
  access(user).ask(user, device(client), reason, nil, minutes)
end

private def fresh(request : Authority::DashboardRequest) : Authority::DashboardRequest
  Authority::DashboardRequest.find!(request.id!)
end

describe Authority::DashboardAccess do
  it "lets nobody approve for themselves, not even a super admin" do
    boss = Factory.with_two_factor(Factory.user(:super_admin))
    other = Factory.with_two_factor(Factory.user)
    Factory.target([boss], [boss, other])
    request = ask(boss, Factory.dashboard_client)
    expect_raises(Authority::Forbidden, "own request") { access(boss).approve(request) }
    expect_raises(Authority::Forbidden, "own request") { access(boss).refuse(request) }
    # nor does the database
    expect_raises(Exception, /decided_by_someone_else/) do
      AuthorityDB.exec("UPDATE dashboard_requests SET approved_at = now(), ends_at = now(), decided_by = user_id")
    end
    access(other).approve(request)
    fresh(request).status.should eq "active"
  end

  it "takes the word only of those the deployment names, with two-factor authentication on" do
    asker, plain = Factory.user, Factory.user
    boss, elsewhere = Factory.with_two_factor(Factory.user(:super_admin)), Factory.with_two_factor(Factory.user)
    Factory.target([asker], [plain])
    Factory.target([asker], [elsewhere], "ledger-staging", "https://ledger-staging.example.com")
    request = ask(asker, Factory.dashboard_client)
    [boss, elsewhere].each do |user|
      expect_raises(Authority::Forbidden, "not one of those") { access(user).approve(request) }
      expect_raises(Authority::Forbidden, "not one of those") { access(user).refuse(request) }
    end
    expect_raises(Authority::Forbidden, "two-factor") { access(plain).approve(request) }
    fresh(request).status.should eq "waiting"
    Factory.events("dashboard_access.approve").select(&.outcome.==("ok")).should be_empty
  end

  it "is not for agents or the command line" do
    user = Factory.user
    agent, _ = McpAgent.token(Factory.user(:viewer))
    expect_raises(Authority::Forbidden) { Authority::DashboardAccess.new(Authority::Actor.command_line) }
    actor = Authority::Actor.user(user).copy_with(agent: Authority::Actor::Agent.new(agent.id!, agent.name))
    expect_raises(Authority::Forbidden) { Authority::DashboardAccess.new(actor) }
  end

  it "asks only for people the deployment names, when somebody else can answer" do
    asker, approver, stranger = Factory.user, Factory.user, Factory.user
    target = Factory.target([asker], [approver])
    client = Factory.dashboard_client
    expect_raises(Authority::Forbidden, "may ask") { ask(stranger, client) }
    expect_raises(Authority::Forbidden, "may ask") { ask(approver, client) }
    expect_raises(Authority::NotFound) { access(asker).ask(asker, device(client, "https://unknown.example.com"), "Checkout answers 500", nil, 60) }

    Authority::User.where(id: approver.id!).update_all(disabled_at: Time.utc)
    expect_raises(Authority::Conflict, "Nobody else") { ask(asker, client) }
    Authority::DashboardTargets.new(Authority::Actor.command_line).allow(target, asker, true, true)
    expect_raises(Authority::Conflict, "Nobody else") { ask(asker, client) }
  end

  it "wants a reason, and a time within what the deployment allows" do
    asker = Factory.user
    Factory.target([asker], [Factory.user], max_minutes: 90)
    client = Factory.dashboard_client
    ["short", "", "two\nlines of a reason", "x" * 301].each { |reason| expect_raises(Authority::Invalid, "reason") { ask(asker, client, reason) } }
    [0, 14, 91, -60].each { |minutes| expect_raises(Authority::Invalid, "minutes") { ask(asker, client, minutes: minutes) } }
    Authority::DashboardRequest.query.count.should eq 0
    ask(asker, client, minutes: 90).minutes.should eq 90
    expect_raises(Authority::Conflict, "open already") { ask(asker, client) }
  end

  it "gives the time the deployment allows now, when it was made shorter meanwhile" do
    asker, approver = Factory.user, Factory.with_two_factor(Factory.user)
    target = Factory.target([asker], [approver])
    request = ask(asker, Factory.dashboard_client, minutes: 240)
    target.max_minutes = 15
    target.save!
    access(approver).approve(request)
    fresh(request).ends_at.not_nil!.should be_close(15.minutes.from_now, 5.seconds)
  end

  it "waits four hours, and is decided once" do
    asker, approver, second = Factory.user, Factory.with_two_factor(Factory.user), Factory.with_two_factor(Factory.user)
    Factory.target([asker], [approver, second])
    client = Factory.dashboard_client
    late = ask(asker, client)
    Authority::DashboardRequest.where(id: late.id!).update_all(expires_at: 1.second.ago)
    fresh(late).status.should eq "expired"
    expect_raises(Authority::Conflict) { access(approver).approve(late) }

    request = ask(asker, client)
    request.expires_at.should be_close(4.hours.from_now, 5.seconds)
    access(approver).refuse(request, "Use staging for that")
    expect_raises(Authority::Conflict) { access(second).approve(request) }
    fresh(request).status.should eq "refused"

    request = ask(asker, client)
    access(asker).revoke(request)
    expect_raises(Authority::Conflict) { access(approver).approve(request) }
    expect_raises(Authority::Conflict) { access(asker).revoke(request) }
  end

  it "has one winner when two people decide at the same moment" do
    asker, approver, second = Factory.user, Factory.with_two_factor(Factory.user), Factory.with_two_factor(Factory.user)
    Factory.target([asker], [approver, second])
    request = ask(asker, Factory.dashboard_client)
    answers = Channel(Symbol).new
    [approver, second, approver, second].each_with_index do |user, index|
      spawn do
        index.even? ? access(user).approve(request) : access(user).refuse(request)
        answers.send(index.even? ? :active : :refused)
      rescue Authority::Conflict
        answers.send(:late)
      end
    end
    told = Array.new(4) { answers.receive }
    told.count(:late).should eq 3
    fresh(request).status.should eq (told - [:late]).first.to_s
  end

  it "is ended by the person, who approves and administrators, and nobody else" do
    asker, approver, stranger = Factory.user, Factory.with_two_factor(Factory.user), Factory.user(:viewer)
    Factory.target([asker], [approver])
    client = Factory.dashboard_client
    [asker, approver, Factory.user(:admin)].each do |user|
      request = ask(asker, client)
      access(approver).approve(request)
      expect_raises(Authority::Forbidden) { access(stranger).revoke(request) }
      access(user).revoke(request)
      fresh(request).status.should eq "revoked"
    end
  end

  it "tells who may approve, and then the person" do
    asker, approver, second = Factory.user, Factory.with_two_factor(Factory.user), Factory.user
    Factory.target([asker], [approver, second, asker])
    request = ask(asker, Factory.dashboard_client, "Checkout <b>answers</b> 500")
    asked = Mailbox.all.dup
    asked.flat_map(&.to).map(&.to_s).sort!.should eq [approver.email, second.email].sort!
    asked.each do |mail|
      mail.text.not_nil!.should contain "Checkout <b>answers</b> 500"
      mail.html.not_nil!.should_not contain "<b>answers</b>"
      mail.text.not_nil!.should contain "/ui/production-access"
    end
    Azu::Mail.clear_deliveries
    access(approver).approve(request)
    told = Mailbox.newest
    told.to.map(&.to_s).should eq [asker.email]
    told.subject.should eq "You may look at ledger-production"
  end

  it "writes down who asked, why, and who answered" do
    asker, approver = Factory.user, Factory.with_two_factor(Factory.user)
    Factory.target([asker], [approver])
    request = ask(asker, Factory.dashboard_client)
    access(approver).approve(request, "Go ahead")
    access(asker).revoke(request)
    {"ask" => asker, "approve" => approver, "revoke" => asker}.each do |action, user|
      event = Factory.events("dashboard_access.#{action}").first
      {event.outcome, event.actor_id, event.target_name}.should eq({"ok", user.id, "ledger-production"})
    end
    detail = Factory.events("dashboard_access.approve").first.detail.to_s
    detail.should contain "Go ahead"
    detail.should contain asker.id!
  end

  it "forgets what ended long ago" do
    asker = Factory.user
    Factory.target([asker], [Factory.user])
    request = ask(asker, Factory.dashboard_client)
    Authority::DashboardAccess.prune
    Authority::DashboardRequest.query.count.should eq 1
    Authority::DashboardRequest.where(id: request.id!).update_all(asked_at: 91.days.ago)
    Authority::DashboardAccess.prune
    Authority::DashboardRequest.query.count.should eq 0
  end
end

describe Authority::DashboardTargets do
  it "is for super admins" do
    [:user, :viewer, :admin].each do |role|
      expect_raises(Authority::Forbidden) { Authority::DashboardTargets.new(Factory.actor(Authority::Role.parse(role.to_s))) }
    end
  end

  it "takes an address without a path, encrypted unless it is this machine" do
    targets = Authority::DashboardTargets.new(Factory.actor(:super_admin))
    wrong = ["http://ledger.example.com", "https://ledger.example.com/", "https://ledger.example.com/a", "https://u:p@ledger.example.com", "https://ledger.example.com?a=1", "ledger.example.com", "ftp://localhost", ""]
    wrong.each do |address|
      expect_raises(Authority::Invalid, "resource") { targets.create(Authority::DashboardTargets::Input.new("ledger", address)) }
    end
    ["https://ledger.example.com", "http://localhost:7070", "http://127.0.0.1:7070"].each_with_index do |address, index|
      targets.create(Authority::DashboardTargets::Input.new("ledger-#{index}", address)).resource.should eq address
    end
    expect_raises(Authority::Conflict) { targets.create(Authority::DashboardTargets::Input.new("ledger-9", "https://ledger.example.com")) }
  end
end
