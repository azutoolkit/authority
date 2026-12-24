require "../spec_helper"

describe Authority::Passwords do
  it "accepts a long passphrase" do
    Authority::Passwords.problems("correct horse battery", "ada@example.com", "Ada Lovelace").should be_empty
  end

  it "names what is wrong" do
    problems = ->(password : String) { Authority::Passwords.problems(password, "lovelace@example.com", "Ada Byron") }
    problems.call("aaaaaaaaaaaaaaaa").should eq ["is too easy to guess"]
    problems.call("my LOVELACE password").should eq ["must not contain your name or email"]
    problems.call("é" * 40 + "abcdefg").should eq ["must be at most 72 bytes"]
  end

  it "matches nothing against a missing digest" do
    Authority::Passwords.matches?(nil, "anything").should be_false
  end
end
