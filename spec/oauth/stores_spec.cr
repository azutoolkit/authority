require "../spec_helper"

# How many of *callers* at the same moment were told yes.
private def winners(callers = 20, &block : -> Bool) : Int32
  answers = Channel(Bool).new
  callers.times { spawn { answers.send((block.call rescue false)) } }
  Array.new(callers) { answers.receive }.count(true)
end

describe "OAuth stores" do
  it "spend a token once, and keep it spent" do
    store = Authority::OAuth::RevocationStore.new
    winners { store.consume("jti", 1.hour) }.should eq 1
    store.revoked?("jti").should be_true
    store.valid?("other").should be_true
    Authority::TokenRevocation.query.first.not_nil!.token_digest.should_not contain "jti"
  end

  it "spend a state and a pushed request once" do
    states = Authority::OAuth::RedisStateStore.new
    states.store("state", 1.minute)
    winners { states.consume("state") }.should eq 1
    states.valid?("state").should be_false
  end

  it "count attempts together, and start over after the window" do
    winners { Authority::Attempts.count!("spec", "key", 5, 1.minute); true }.should eq 5
    error = expect_raises(Authority::TooManyAttempts) { Authority::Attempts.count!("spec", "key", 5, 1.minute) }
    error.retry_after.should be <= 1.minute
    Authority::Attempts.count!("spec", "another key", 5, 1.minute)
  end

  it "decide about a device once" do
    user = Factory.user
    client, _ = Factory.client(confidential: false, grants: ["urn:ietf:params:oauth:grant-type:device_code"], redirect_uris: [] of String)
    Authority::DeviceCode.new(client.id!, "digest", "BCDF-GHJK", "openid", 5, Azu::Clock.now + 5.minutes).save!
    approvals = Authority::DeviceApprovals.new(user, Authority::Actor.user(user))
    device = approvals.find("bcdfghjk").not_nil!
    turn = Atomic(Int32).new(0)
    winners { approvals.decide(device, allow: turn.add(1).even?) }.should eq 1
    approvals.find("BCDF-GHJK").should be_nil
  end

  it "take a one-time code, a recovery code and a mailed link once" do
    user = Factory.user
    actor = Authority::Actor.user(user)
    secret = Authority::TwoFactor.new(user, actor).start.secret
    code = ->(offset : Int32) { Authority::Totp.code(Authority::Base32.decode(secret).not_nil!, Authority::Totp.step(Azu::Clock.now) + offset) }
    recovery = Authority::TwoFactor.new(user, actor).confirm(code.call(-1))
    [code.call(0), recovery.first].each do |given|
      Authority.redis.run("flush") { |redis| redis.flushdb }
      # Ten at once stay below the limit on guesses
      winners(10) { Authority::TwoFactor.new(user, actor).verify(given); true }.should eq 1
    end
    link = Authority::MailedLinks.issue(user, :reset_password)
    winners { Authority::MailedLinks.use(link, :reset_password) }.should eq 1
  end

  it "forget what has expired" do
    store = Authority::OAuth::RevocationStore.new
    with_fake_clock do |clock|
      store.revoke("soon", 1.minute)
      store.revoke("later", 1.day)
      clock.advance(1.hour)
      Authority::Housekeeping.run
      {store.revoked?("soon"), store.revoked?("later")}.should eq({false, true})
    end
  end
end

describe "Where a request comes from" do
  it "is not what the caller claims" do
    request = HTTP::Request.new("GET", "/", HTTP::Headers{"X-Forwarded-For" => "203.0.113.9"})
    request.remote_address = Socket::IPAddress.new("198.51.100.7", 1234)
    context = HTTP::Server::Context.new(request, HTTP::Server::Response.new(IO::Memory.new))
    context.client_ip.should eq "198.51.100.7"
  end
end
