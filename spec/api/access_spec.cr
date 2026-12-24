require "../spec_helper"

private def code(response) : String
  response.json["error"]["code"].as_s
end

describe "the API" do
  describe "access" do
    it "starts with the site, whose pages have no access rules of their own" do
      handlers = Authority.handlers
      Azu::App.default.validate_pipeline!(handlers)
      Authority::API.app.validate_pipeline!(handlers)
    end

    it "does not start without what signs its callers in" do
      without = Authority.handlers.reject(Authority::API::Gate)
      expect_raises(Azu::Configuration::BootError, /AuthenticationStage/) { Authority::API.app.validate_pipeline!(without) }
    end

    it "tells a stranger nothing about what is there" do
      visitor = Browser.new
      {visitor.api("GET", "/users"), visitor.api("GET", "/nothing-here"), visitor.api("POST", "/users", {email: "a@example.com"})}.each do |refused|
        refused.status_code.should eq 401
        code(refused).should eq "unauthorized"
      end
    end

    it "lets a viewer read and an administrator write" do
      user, viewer, admin = Browser.of(:user), Browser.of(:viewer), Browser.of(:admin)
      user.api("GET", "/users").status_code.should eq 403
      user.api("GET", "/me").status_code.should eq 200
      viewer.api("GET", "/users").status_code.should eq 200
      viewer.api("POST", "/users", {email: "new@example.com", name: "New"}).status_code.should eq 403
      viewer.api("GET", "/audit-events/export").status_code.should eq 403
      admin.api("POST", "/users", {email: "new@example.com", name: "New"}).status_code.should eq 201
      admin.api("POST", "/signing-keys", {immediately: false}).status_code.should eq 403
    end

    it "takes no change without the header another site cannot send" do
      admin = Browser.of(:admin)
      refused = admin.api("POST", "/users", {email: "new@example.com", name: "New"}, HTTP::Headers.new)
      refused.status_code.should eq 403
      foreign = HTTP::Headers{"X-Requested-With" => "authority", "Origin" => "https://evil.example.com"}
      admin.api("POST", "/users", {email: "new@example.com", name: "New"}, foreign).status_code.should eq 403
      Authority::User.with_email("new@example.com").should be_nil
    end

    it "ends with the session, the account and the role" do
      user = Factory.user(:admin)
      browser = Browser.of(user)
      browser.api("GET", "/users").status_code.should eq 200
      user.update_columns(role: "user")
      browser.api("GET", "/users").status_code.should eq 403
      Authority::Accounts.new(Factory.actor(:super_admin)).disable(user)
      browser.api("GET", "/me").status_code.should eq 401
    end

    it "asks for a second factor first when this server wants one" do
      Authority::Settings.change("two_factor_console", "true", Factory.actor(:super_admin))
      viewer = Browser.of(:viewer)
      refused = viewer.api("GET", "/users")
      refused.status_code.should eq 403
      code(refused).should eq "two_factor_required"
      viewer.api("GET", "/me").json["two_factor_required"].should be_true

      secret = viewer.api("POST", "/me/two-factor", {password: Factory::PASSWORD}).json["secret"].as_s
      viewer.api("POST", "/me/two-factor/confirm", {code: Factory.app_code(secret)}).json["recovery_codes"].size.should eq 10
      viewer.api("GET", "/users").status_code.should eq 200
      # Someone who never opens the console is left alone
      Browser.of(:user).api("GET", "/me/sessions").status_code.should eq 200
    end

    it "answers what a service refuses with the field and the reason" do
      admin = Browser.of(:admin)
      refused = admin.api("POST", "/users", {email: "nonsense", name: "New", role: "user"})
      refused.status_code.should eq 422
      refused.json["error"]["details"].to_json.should contain "email"
      admin.api("GET", "/users/nobody").status_code.should eq 404
      admin.api("POST", "/users", {email: "a@example.com", name: "A", role: "king"}).status_code.should eq 422
      admin.api("PATCH", "/users").status_code.should eq 405
    end
  end
end
