require "../spec_helper"

private DETAILS = {"approval" => "a1b2", "approver" => "sam", "approver_key" => "SHA256:sam", "person_key" => "SHA256:ana", "reason" => "Sign-in is\nslow"}

private def event(action : String, ended : String? = nil, details = DETAILS) : Azu::Instrumentation::AuditEvent
  Azu::Instrumentation::AuditEvent.new(action, ended ? "DELETE" : "POST", nil, "/session", Azu::Auth::Identity.new("ana", "ana"), 200,
    Azu::Instrumentation::AuditOutcome::Succeeded, ended, 2.seconds, "visit-1", ended ? nil : "127.0.0.1", details)
end

private def configuration(enabled : Bool) : Azu::Configuration
  Azu::Configuration.new.tap do |config|
    config.env = Azu::Environment::Test
    config.remote_dashboard = Azu::Dev::Remote::Configuration.new(enabled)
    config.remote_dashboard.url = "https://auth.example.com"
  end
end

# The log cannot be written while the block runs.
private def without_audit_log(&)
  AuthorityDB.exec("ALTER TABLE audit_events RENAME TO audit_events_away")
  yield
ensure
  AuthorityDB.exec("ALTER TABLE audit_events_away RENAME TO audit_events")
end

describe Authority::DashboardSessions do
  it "records who looks, who approved it and why, and then how it ended" do
    Authority::DashboardSessions.record(event("dashboard.session_start", details: DETAILS.merge({"ticket" => "OPS-7"})))
    Authority::DashboardSessions.record(event("dashboard.session_end", ended: "idle"))

    opened = Factory.events("dashboard.open").first
    {opened.actor_type, opened.actor_name, opened.ip, opened.outcome}.should eq({"operator", "ana", "127.0.0.1", "ok"})
    detail = opened.detail.not_nil!
    {detail["approver"], detail["approver_key"], detail["person_key"]}.should eq({"sam", "SHA256:sam", "SHA256:ana"})
    {detail["approval"], detail["reason"], detail["ticket"]}.should eq({"a1b2", "Sign-in isslow", "OPS-7"})

    closed = Factory.events("dashboard.close").first
    {closed.actor_name, closed.target_id}.should eq({"ana", opened.target_id})
    closed.detail.not_nil!["because"].should eq "idle"
  end

  it "ignores every other audit event of Azu" do
    Authority::DashboardSessions.record(event("user.create"))
    Authority::AuditEvent.count.should eq 0
  end

  it "raises when the opening cannot be recorded, so that Azu lets nobody in, and lets a visit end all the same" do
    without_audit_log do
      expect_raises(Exception) { Authority::DashboardSessions.record(event("dashboard.session_start")) }
      Authority::DashboardSessions.record(event("dashboard.session_end", ended: "idle"))
    end
  end

  it "asks Azu for audit events only while the dashboard is on" do
    off, on = configuration(false), configuration(true)
    Authority::DashboardSessions.install(off)
    Authority::DashboardSessions.install(on)

    off.emit_audit!(event("dashboard.session_start"))
    off.audit.enabled?.should be_false
    Factory.events("dashboard.open").should be_empty

    on.emit_audit!(event("dashboard.session_start"))
    Factory.events("dashboard.open").size.should eq 1
  end

  it "names the deployment after the address of this server, unless it was given another name" do
    config = configuration(true)
    config.remote_dashboard.url = ""
    Authority::DashboardSessions.install(config)
    {config.remote_dashboard.url, config.remote_dashboard.app_name}.should eq({Authority::PublicAddress.to_s, "Authority"})

    named = configuration(true)
    Authority::DashboardSessions.install(named)
    named.remote_dashboard.url.should eq "https://auth.example.com"
  end

  it "is off by default, and does not start with nobody on its list" do
    Azu::CONFIG.remote_dashboard.enabled?.should be_false

    config = configuration(true)
    Authority::DashboardSessions.install(config)
    config.remote_dashboard.problem.to_s.should contain("REMOTE_DASHBOARD_PEOPLE")
  end
end
