require "../spec_helper"

describe Authority::SecretBox do
  it "opens what it sealed, for the same purpose only" do
    sealed = Authority::SecretBox.seal("secret", "a")
    sealed.should_not contain "secret"
    Authority::SecretBox.seal("secret", "a").should_not eq sealed
    Authority::SecretBox.open(sealed, "a").should eq "secret"
    [{sealed, "b"}, {sealed[0...-2] + "AA", "a"}, {"v1.", "a"}, {"", "a"}].each do |text, purpose|
      expect_raises(Authority::SecretBox::Unreadable) { Authority::SecretBox.open(text, purpose) }
    end
  end
end

describe Authority::Totp do
  # RFC 6238, appendix B
  it "makes the codes of the standard" do
    {59 => "94287082", 1111111109 => "07081804", 1234567890 => "89005924", 20000000000 => "65353130"}.each do |time, code|
      Authority::Totp.code("12345678901234567890".to_slice, Authority::Totp.step(Time.unix(time)), 8).should eq code
    end
  end

  it "takes a code one step early or late, and nothing else" do
    secret = Authority::Totp.generate_secret
    key = Authority::Base32.decode(secret).not_nil!
    now = Time.unix(1_700_000_000)
    step = Authority::Totp.step(now)
    (-2..2).map { |offset| Authority::Totp.match(secret, Authority::Totp.code(key, step + offset), now) }.should eq [nil, step - 1, step, step + 1, nil]
    ["", "12345", "1234567", "abcdef"].each { |text| Authority::Totp.match(secret, text, now).should be_nil }
  end
end

describe Authority::SigningKeys do
  after_each { AuthorityDB.exec("TRUNCATE signing_keys"); Authority::SigningKeys.forget }

  it "publishes a new key before it signs, and the old one until its tokens have expired" do
    with_fake_clock do |clock|
      Authority::SigningKeys.forget
      old = Authority::SigningKeys.ring.id
      key = Authority::SigningKeys.rotate(Factory.actor(:super_admin))
      ring = Authority::SigningKeys.ring
      ring.id.should eq old
      ring.public_pems.keys.should contain key.id

      clock.advance(16.minutes)
      Authority::SigningKeys.ring.id.should eq key.id
      Authority::SigningKeys.ring.public_pems.keys.should contain old
      Authority::SigningKeys.prune
      Authority::SigningKey.query.count.should eq 2

      clock.advance(31.days)
      Authority::SigningKeys.prune
      Authority::SigningKeys.ring.public_pems.keys.should eq [key.id]
    end
  end

  it "drops every old key when one leaked" do
    key = Authority::SigningKeys.rotate(Factory.actor(:super_admin), now: true)
    Authority::SigningKeys.ring.public_pems.keys.should eq [key.id]
    key.sealed_private_pem.should_not contain "PRIVATE"
  end

  it "is for super admins" do
    expect_raises(Authority::Forbidden) { Authority::SigningKeys.rotate(Factory.actor(:admin)) }
  end
end
