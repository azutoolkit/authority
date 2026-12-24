require "../spec_helper"

private def input(**changes) : Authority::Clients::Input
  Authority::Clients::Input.new("Notes", true, [Factory::APP]).copy_with(**changes)
end

private def refused(field : String, given : Authority::Clients::Input)
  error = expect_raises(Authority::Invalid) { Authority::Clients.new(Factory.actor(:admin)).create(given) }
  error.errors.keys.should eq [field]
end

describe Authority::Clients do
  it "keeps only a digest of the secret, also in the audit log" do
    client, secret = Authority::Clients.new(Factory.actor(:admin)).create(input)
    secret = secret.not_nil!
    stored = Authority::Client.find_by(id: client.id!).not_nil!
    stored.secret_digest.should eq Authority::Digests.of(secret)
    Factory.events("client.create").first.detail.to_json.should_not contain secret
  end

  it "is for administrators" do
    expect_raises(Authority::Forbidden) { Authority::Clients.new(Factory.actor(:viewer)) }
  end

  it "takes no address that a stranger could receive a code at" do
    ["http://app.example.com/cb", "https://app.example.com/cb#x", "https://*.example.com/cb", "javascript:alert(1)", "data:text/html,x", "//app.example.com", "https://user@app.example.com/"].each do |address|
      refused("redirect_uris", input(redirect_uris: [address]))
    end
    refused("post_logout_redirect_uris", input(post_logout_redirect_uris: ["http://app.example.com/"]))
  end

  it "says which field is wrong" do
    refused("name", input(name: " "))
    refused("redirect_uris", input(redirect_uris: [] of String))
    refused("scopes", input(scopes: ["root"]))
    refused("grant_types", input(grant_types: ["password"]))
    refused("grant_types", input(grant_types: ["client_credentials"], confidential: false))
    refused("logo_uri", input(logo_uri: "http://example.com/x.png"))
  end

  it "cannot change whether an application keeps a secret" do
    clients = Authority::Clients.new(Factory.actor(:admin))
    client, _ = clients.create(input)
    expect_raises(Authority::Invalid) { clients.update(client, input(confidential: false)) }
  end
end

describe Authority::Redirects do
  it "compares addresses exactly, except for the port of the person's own machine" do
    Authority::Redirects.match?([Factory::APP], Factory::APP).should be_true
    ["#{Factory::APP}/", Factory::APP.upcase, "#{Factory::APP}?a=1"].each { |address| Authority::Redirects.match?([Factory::APP], address).should be_false }
    Authority::Redirects.match?(["http://127.0.0.1/cb"], "http://127.0.0.1:51000/cb").should be_true
    Authority::Redirects.match?(["http://127.0.0.1/cb"], "http://127.0.0.1:51000/other").should be_false
    Authority::Redirects.match?(["http://127.0.0.1/cb"], "http://127.0.0.1.evil.example.com/cb").should be_false
  end

  it "adds to a query that is there" do
    Authority::Redirects.with_params("https://a.example.com/?x=1", {"code" => "a b", "state" => ""}).should eq "https://a.example.com/?x=1&code=a+b"
  end
end
