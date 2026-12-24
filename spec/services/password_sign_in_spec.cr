require "../spec_helper"

private def sign_in(email : String, password : String = Factory::PASSWORD) : Authority::User
  Authority::PasswordSignIn.new(Authority::Actor.visitor("203.0.113.7")).call(email, password)
end

describe Authority::PasswordSignIn do
  it "gives the account for its password, whatever the case of the email" do
    user = Factory.user(email: "ada@example.com")
    sign_in("Ada@Example.com ").id.should eq user.id
  end

  it "says the same for an unknown account, a wrong password and a disabled account" do
    Factory.user(email: "ada@example.com")
    off = Factory.user(email: "off@example.com")
    Authority::Accounts.new(Authority::Actor.command_line).disable(off)

    messages = [{"nobody@example.com", Factory::PASSWORD}, {"ada@example.com", "wrong"}, {"off@example.com", Factory::PASSWORD}]
      .map { |email, password| expect_raises(Authority::SignInRefused) { sign_in(email, password) }.message }
    messages.uniq.size.should eq 1
    Factory.events("session.sign_in").compact_map(&.detail.try(&.["reason"].as_s)).should eq ["unknown_account", "wrong_password", "disabled"]
  end

  it "does not write a password that was typed as an email to the log" do
    expect_raises(Authority::SignInRefused) { sign_in("hunter2 and more") }
    Factory.events("session.sign_in").map(&.target_name).should eq ["(not an address)"]
  end

  it "has no password for an account made without one" do
    Factory.user(email: "social@example.com", password: nil)
    expect_raises(Authority::SignInRefused) { sign_in("social@example.com", "") }
  end

  it "locks the account after repeated failures and opens it again later" do
    with_fake_clock do |clock|
      Factory.user(email: "ada@example.com")
      5.times { expect_raises(Authority::SignInRefused) { sign_in("ada@example.com", "wrong") } }
      expect_raises(Authority::SignInRefused) { sign_in("ada@example.com") }
      clock.advance(16.minutes)
      sign_in("ada@example.com")
    end
  end

  it "forgets the failures after a sign-in" do
    Factory.user(email: "ada@example.com")
    3.times do
      4.times { expect_raises(Authority::SignInRefused) { sign_in("ada@example.com", "wrong") } }
      sign_in("ada@example.com")
    end
  end

  it "looks at no more passwords than the threshold when they come at once" do
    Factory.user(email: "ada@example.com")
    done = Channel(Nil).new
    20.times do
      spawn do
        sign_in("ada@example.com", "wrong")
      rescue Authority::SignInRefused
      ensure
        done.send nil
      end
    end
    20.times { done.receive }
    reasons = Factory.events("session.sign_in").compact_map(&.detail.try(&.["reason"].as_s)).tally
    reasons.should eq({"wrong_password" => 5, "locked" => 15})
  end
end
