require "../spec_helper"

describe Authority::Audit do
  it "writes the attempt before the change, and what became of it after" do
    Authority::Audit.critical("test.change", Authority::Actor.system) do
      Factory.events("test.change").first.outcome.should eq "pending"
    end
    expect_raises(Exception, "boom") { Authority::Audit.critical("test.change", Authority::Actor.system) { raise "boom" } }
    expect_raises(Authority::Conflict) do
      Authority::Audit.critical("test.change", Authority::Actor.system) { raise Authority::Conflict.new("no") }
    end
    Factory.events("test.change").map(&.outcome).sort.should eq ["failed", "ok", "refused"]
  end

  it "takes control characters out of text that came from outside" do
    Authority::Audit.clean("a\nb\e[31m\u202Ec").should eq "ab[31mc"
    Authority::Audit.clean("x" * 1000).not_nil!.size.should eq 300
  end

  it "tells the developer's tools that somebody signed in, without a name" do
    environment = Azu::CONFIG.env
    Azu::CONFIG.env = Azu::Environment::Development
    Azu::Dev::IntegrationEvents.reset
    user = Factory.user
    Authority::Audit.record("session.sign_in", Authority::Actor.system, Authority::Audit::Target.user(user), "refused")
    Authority::Audit.record("session.sign_out", Authority::Actor.system, Authority::Audit::Target.user(user))
    Authority::Audit.record("client.create", Authority::Actor.system)

    seen = Azu::Dev::IntegrationEvents.snapshot[:sessions][:recent]
    seen.map { |event| {event[:event], event[:outcome]} }.should eq [{"sign-out", "accepted"}, {"sign-in", "rejected"}]
    seen.to_json.should_not contain user.email
  ensure
    Azu::Dev::IntegrationEvents.reset
    environment.try { |env| Azu::CONFIG.env = env }
  end
end
