require "../spec_helper"
require "csv"

private def event(action : String, name : String? = nil, outcome = "ok") : Nil
  Authority::Audit.record(action, Authority::Actor.new("user", Authority::Role::Admin, "u1", name, "203.0.113.9"),
    Authority::Audit::Target.new("user", "t1", "Target"), outcome)
end

describe "the audit log in the API" do
  it "is read by action, outcome, person, text and time" do
    event("user.role", "ada@example.com")
    event("user.disable", "grace@example.com", "refused")
    event("client.create", "ada@example.com")
    viewer = Browser.of(:viewer)
    actions = ->(query : String) { viewer.api("GET", "/audit-events?#{query}").json["items"].as_a.map(&.["action"].as_s) }

    actions.call("action=user.role").should eq ["user.role"]
    actions.call("action=user.&actor_id=u1").should eq ["user.disable", "user.role"]
    actions.call("outcome=refused").should eq ["user.disable"]
    actions.call("q=ada&actor_id=u1").should eq ["client.create", "user.role"]
    actions.call("q=203.0.113.9").size.should eq 3
    actions.call("target_id=t1&limit=1").should eq ["client.create"]
    actions.call("to=2020-01-01T00:00:00Z").should be_empty
    actions.call("actor_id=u1&from=2020-01-01T00:00:00Z").size.should eq 3
    viewer.api("GET", "/audit-events?from=yesterday").status_code.should eq 422
  end

  it "is downloaded as a file that runs nothing in a spreadsheet, and says who took it" do
    event("user.role", %(=HYPERLINK("https://evil.example.com")))
    admin = Browser.of(:admin)
    file = admin.api("GET", "/audit-events/export?actor_id=u1")
    file.headers["Content-Type"].should start_with "text/csv"
    file.headers["Content-Disposition"].should match /\Aattachment; filename="audit-\d{8}T\d{6}Z\.csv"\z/
    rows = CSV.parse(file.body)
    rows.size.should eq 2
    rows[1][rows[0].index!("actor_name")].should start_with "'="

    JSON.parse(admin.api("GET", "/audit-events/export?format=json&actor_id=u1").body)[0]["action"].should eq "user.role"
    Factory.events("audit.export").size.should eq 2
    admin.api("GET", "/audit-events/export?format=xml").status_code.should eq 422
  end

  it "gives every event of a long log once" do
    1201.times { event("user.unlock") }
    seen = [] of String
    Authority::AuditSearch.new(action: "user.unlock").each(100_000) { |row| seen << row.id! }
    {seen.size, seen.uniq.size}.should eq({1201, 1201})
    count = 0
    Authority::AuditSearch.new(action: "user.unlock").each(700) { count += 1 }
    count.should eq 700
  end
end
