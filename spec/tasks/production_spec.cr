require "../spec_helper"

private def run(name : String, *arguments) : String
  String.build { |output| Azu::App.default.tasks.run(name, arguments.to_a.map(&.as(String)), output) }
end

describe "the tasks a listed person may run on a deployed server" do
  it "are these two and no other" do
    Azu::App.default.tasks.all.select(&.remote?).map(&.name).should eq(%w[accounts:unlock housekeeping:run])
  end

  it "lift a lock, and the log says so" do
    user = Factory.user
    user.update_columns(failed_sign_ins: 9, locked_until: Azu::Clock.now + 1.hour)

    run("accounts:unlock", "email=#{user.email}").should eq "Unlocked #{user.email}\n"

    Authority::User.find!(user.id!).locked_until.should be_nil
    Factory.events("user.unlock").first.actor_type.should eq "operator"
    expect_raises(Authority::NotFound, "There is no account for nobody@example.com") { run("accounts:unlock", "email=nobody@example.com") }
  end

  it "delete what has expired" do
    run("housekeeping:run").should eq "Deleted what has expired.\n"
  end
end
