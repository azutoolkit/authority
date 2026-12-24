require "../spec_helper"

describe Authority::Sessions do
  it "finds the person by the token, and stores only its digest" do
    user = Factory.user
    session, token = Authority::Sessions.start(user, ["pwd", "otp"], "203.0.113.7", "Firefox\u0000")
    current = Authority::Sessions.find(token).not_nil!
    current.user.id.should eq user.id
    current.session.amr.should eq ["pwd", "otp"]
    session.token_digest.should_not contain token
    session.user_agent.should eq "Firefox"
  end

  it "knows no other token" do
    Authority::Sessions.find("").should be_nil
    Authority::Sessions.find("x" * 43).should be_nil
    Authority::Sessions.find("x" * 5000).should be_nil
  end

  it "ends when it has not been used, however long it had left" do
    with_fake_clock do |clock|
      _, token = Authority::Sessions.start(Factory.user, ["pwd"])
      clock.advance(119.minutes)
      Authority::Sessions.find(token).should_not be_nil
      clock.advance(119.minutes)
      Authority::Sessions.find(token).should_not be_nil
      clock.advance(120.minutes)
      Authority::Sessions.find(token).should be_nil
    end
  end

  it "ends after its lifetime, however much it was used" do
    with_fake_clock do |clock|
      _, token = Authority::Sessions.start(Factory.user, ["pwd"])
      11.times { clock.advance(1.hour); Authority::Sessions.find(token).should_not be_nil }
      clock.advance(1.hour)
      Authority::Sessions.find(token).should be_nil
    end
  end

  it "ends when it is revoked" do
    session, token = Authority::Sessions.start(Factory.user, ["pwd"])
    Authority::Sessions.revoke(session)
    Authority::Sessions.find(token).should be_nil
  end

  it "deletes only sessions that ended long ago" do
    with_fake_clock do |clock|
      user = Factory.user
      Authority::Sessions.start(user, ["pwd"])
      clock.advance(31.days)
      _, token = Authority::Sessions.start(user, ["pwd"])
      Authority::Sessions.prune.should eq 1
      Authority::Sessions.find(token).should_not be_nil
    end
  end
end
