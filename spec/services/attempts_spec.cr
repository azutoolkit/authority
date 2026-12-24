require "../spec_helper"

describe Authority::Attempts do
  it "counts an IPv6 network as one, and other keys as they are" do
    2.times { |index| Authority::Attempts.count!("spec", "2001:db8:1:2::#{index}", 2, 1.minute) }
    expect_raises(Authority::TooManyAttempts) { Authority::Attempts.count!("spec", "2001:db8:1:2:ffff::1", 2, 1.minute) }
    Authority::Attempts.count!("spec", "2001:db8:1:3::1", 2, 1.minute)
    Authority::Attempts.count!("spec", "203.0.113.7", 2, 1.minute)
    Authority::Attempts.count!("spec", "someone", 2, 1.minute)
  end
end
