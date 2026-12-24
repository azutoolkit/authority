require "../spec_helper"

describe "health" do
  it "says the process is up" do
    response = Azu::Testing::Client.new.get("/health")
    response.status_code.should eq 200
    response.json["version"].should eq Authority::VERSION
  end

  it "is ready when PostgreSQL and Redis answer" do
    response = Azu::Testing::Client.new.get("/ready")
    response.status_code.should eq 200
    response.json["checks"].should eq JSON.parse(%({"database":true,"redis":true}))
  end
end

describe "Authority.handlers" do
  it "mounts no development tooling outside development" do
    Authority.dev_handlers.should be_empty
  end
end
