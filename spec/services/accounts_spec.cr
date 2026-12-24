require "../spec_helper"

private def as_role(role : Authority::Role) : Authority::Accounts
  Authority::Accounts.new(Factory.actor(role))
end

describe Authority::Accounts do
  describe "#create" do
    it "keeps the email in one spelling, so the same address cannot be used twice" do
      Factory.user(email: " Ada@Example.com ").email.should eq "ada@example.com"
      expect_raises(Authority::Conflict) { Factory.user(email: "ADA@example.com") }
      Factory.events("user.create").map(&.outcome).should eq ["ok", "refused"]
    end

    it "applies the password rules" do
      error = expect_raises(Authority::Invalid) { Factory.user(password: "short") }
      error.errors["password"].should contain "must be at least 12 characters"
      Authority::User.count.should eq 0
    end

    it "refuses an address or a name that is none" do
      error = expect_raises(Authority::Invalid) { as_role(:admin).create("ada@localhost", "Ada\nLovelace") }
      error.errors.keys.should eq ["email", "name"]
    end

    it "lets nobody hand out more than their own role" do
      expect_raises(Authority::Forbidden) { as_role(:admin).create("eve@example.com", "Eve", role: :super_admin) }
      expect_raises(Authority::Forbidden) { as_role(:viewer).create("eve@example.com", "Eve", role: :viewer) }
    end
  end

  # 1.4.5 let an administrator make themselves super admin and reset a super admin's password.
  describe "privilege" do
    it "does not let an admin raise anyone to super admin" do
      user = Factory.user
      expect_raises(Authority::Forbidden) { as_role(:admin).change_role(user, :super_admin) }
      Authority::User.find!(user.id!).role.should eq "user"
    end

    it "does not let anyone change their own role" do
      admin = Factory.user(:super_admin)
      Factory.user(:super_admin)
      expect_raises(Authority::Forbidden) { Authority::Accounts.new(Authority::Actor.user(admin)).change_role(admin, :admin) }
    end

    it "does not let an admin touch a super admin" do
      boss = Factory.user(:super_admin)
      accounts = as_role(:admin)
      expect_raises(Authority::Forbidden) { accounts.set_password(boss, "another long password") }
      expect_raises(Authority::Forbidden) { accounts.disable(boss) }
      expect_raises(Authority::Forbidden) { accounts.change_role(boss, :user) }
      expect_raises(Authority::Forbidden) { accounts.delete(boss) }
      expect_raises(Authority::Forbidden) { accounts.unlock(boss) }
    end
  end

  describe "the last super admin" do
    it "cannot be demoted, disabled or deleted" do
      boss = Factory.user(:super_admin)
      accounts = Authority::Accounts.new(Authority::Actor.command_line)
      expect_raises(Authority::Conflict) { accounts.change_role(boss, :admin) }
      expect_raises(Authority::Conflict) { accounts.disable(boss) }
      expect_raises(Authority::Conflict) { accounts.delete(boss) }
      Authority::User.find!(boss.id!).role.should eq "super_admin"
    end

    it "is still there after two removals at the same moment" do
      bosses = [Factory.user(:super_admin), Factory.user(:super_admin)]
      done = Channel(Bool).new
      bosses.each do |boss|
        spawn do
          Authority::Accounts.new(Authority::Actor.command_line).change_role(boss, :user)
          done.send true
        rescue Authority::Conflict
          done.send false
        end
      end
      Array.new(2) { done.receive }.count(true).should eq 1
      Authority::User.where(role: "super_admin").count.should eq 1
    end

    it "does not count one that is disabled" do
      boss, other = Factory.user(:super_admin), Factory.user(:super_admin)
      accounts = Authority::Accounts.new(Authority::Actor.command_line)
      accounts.disable(other)
      expect_raises(Authority::Conflict) { accounts.disable(boss) }
    end
  end

  # 1.4.5 left every session open after a password reset.
  it "ends the other sessions when the password changes" do
    user = Factory.user
    kept, kept_token = Authority::Sessions.start(user, ["pwd"])
    _, other_token = Authority::Sessions.start(user, ["pwd"])
    Authority::Accounts.new(Authority::Actor.user(user)).set_password(user, "another long password", keep: kept)

    Authority::Sessions.find(kept_token).should_not be_nil
    Authority::Sessions.find(other_token).should be_nil
  end

  it "ends the sessions of an account that is disabled, and lets it back in when enabled" do
    user = Factory.user
    _, token = Authority::Sessions.start(user, ["pwd"])
    accounts = as_role(:admin)
    accounts.disable(user)
    Authority::Sessions.find(token).should be_nil
    accounts.enable(user)
    Authority::Sessions.find(token).should be_nil
    Authority::User.find!(user.id!).enabled?.should be_true
  end

  it "deletes an account and keeps what the log says about it" do
    user = Factory.user(email: "gone@example.com")
    Authority::Sessions.start(user, ["pwd"])
    as_role(:admin).delete(user)
    Authority::User.with_email("gone@example.com").should be_nil
    Authority::UserSession.count.should eq 0
    Factory.events("user.delete").first.target_name.should eq "gone@example.com"
  end
end
