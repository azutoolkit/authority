require "../spec_helper"

describe Authority::PublicAddress do
  it "is this machine when it is not set, but never in production" do
    given = ENV["AUTHORITY_URL"]?
    ENV.delete("AUTHORITY_URL")
    Authority::PublicAddress.configured(strict: false).should start_with "http://localhost:"
    expect_raises(ArgumentError, "AUTHORITY_URL is not set") { Authority::PublicAddress.configured(strict: true) }
  ensure
    ENV["AUTHORITY_URL"] = given
  end

  it "accepts https, or http on this machine, and nothing after the host" do
    Authority::PublicAddress.parse("https://id.example.com/").to_s.should eq "https://id.example.com"
    Authority::PublicAddress.parse("http://localhost:4000").to_s.should eq "http://localhost:4000"
    ["http://id.example.com", "id.example.com", "https://id.example.com/auth", "https://id.example.com?a=b"].each do |text|
      expect_raises(ArgumentError, "AUTHORITY_URL must") { Authority::PublicAddress.parse(text) }
    end
  end
end
