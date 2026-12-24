require "../spec_helper"

describe Authority::Settings do
  # 1.4.5 saved settings nothing read, and recorded no change.
  it "applies a change and records who made it" do
    admin = Factory.actor(:admin)
    Authority::Settings.change("password_min_length", "20", admin)
    Authority::Settings.password_min_length.should eq 20
    expect_raises(Authority::Invalid) { Factory.user(password: "correct horse 1") }

    event = Factory.events("setting.change").first
    event.actor_id.should eq admin.id
    event.detail.should eq JSON.parse(%({"from":"12","to":"20"}))
  end

  it "changes a setting twice" do
    admin = Factory.actor(:admin)
    Authority::Settings.change("session_hours", "2", admin)
    Authority::Settings.change("session_hours", "3", admin)
    Authority::Settings.session_lifetime.should eq 3.hours
  end

  it "refuses values out of range, unknown names and people who are no administrator" do
    admin = Factory.actor(:admin)
    expect_raises(Authority::Invalid) { Authority::Settings.change("password_min_length", "3", admin) }
    expect_raises(Authority::Invalid) { Authority::Settings.change("password_min_length", "many", admin) }
    expect_raises(Authority::NotFound) { Authority::Settings.change("nothing", "1", admin) }
    expect_raises(Authority::Forbidden) { Authority::Settings.change("session_hours", "2", Factory.actor(:viewer)) }
  end

  it "lets the environment lock a value" do
    ENV["AUTHORITY_SESSION_HOURS"] = "4"
    Authority::Settings.session_lifetime.should eq 4.hours
    expect_raises(Authority::Conflict) { Authority::Settings.change("session_hours", "2", Factory.actor(:admin)) }
    ENV["AUTHORITY_SESSION_HOURS"] = "soon"
    expect_raises(ArgumentError, "AUTHORITY_SESSION_HOURS must be a whole number") { Authority::Settings.check_environment }
  ensure
    ENV.delete("AUTHORITY_SESSION_HOURS")
  end
end
