require "../spec_helper"

private def emails(answer) : Array(String)
  answer.json["items"].as_a.map(&.["email"].as_s)
end

describe "the API for accounts" do
  it "invites someone, who sets a password with the mailed link" do
    admin = Browser.of(:admin)
    made = admin.api("POST", "/users", {email: "Grace@Example.com", name: "Grace Hopper", role: "viewer"})
    made.status_code.should eq 201
    made.json["email"].should eq "grace@example.com"
    made.json["has_password"].should be_false

    path = Mailbox.link
    Browser.new.submit(path, {"password" => "a new long password"}).location.should eq "/sign-in"
    user = Authority::User.with_email("grace@example.com").not_nil!
    user.email_verified?.should be_true
    Browser.new.sign_in(user, "a new long password").location.should eq "/"
    admin.api("POST", "/users", {email: "grace@example.com", name: "Again"}).status_code.should be >= 409
  end

  it "gives pages, newest first, without losing or repeating anyone" do
    made = Array.new(5) { |index| Factory.user(email: "p#{index}@example.com").email }
    viewer = Browser.of(:viewer)
    seen, cursor = [] of String, nil
    loop do
      answer = viewer.api("GET", "/users?limit=2&q=example.com#{cursor.try { |id| "&cursor=#{id}" }}")
      seen.concat(emails(answer))
      cursor = answer.json["next_cursor"].as_s?
      break unless cursor
    end
    seen.size.should eq seen.uniq.size
    (seen & made).should eq made.reverse
    viewer.api("GET", "/users?limit=100000").status_code.should eq 200
    viewer.api("GET", "/users?limit=-1").json["items"].size.should eq 1
  end

  it "finds by what was typed, and by role and state" do
    Factory.user(email: "under_score@example.com")
    Factory.user(email: "underXscore@example.com")
    off = Factory.user(email: "off@example.com")
    Authority::Accounts.new(Factory.actor(:super_admin)).disable(off)
    locked = Factory.user(email: "locked@example.com")
    locked.update_columns(locked_until: 5.minutes.from_now)
    viewer = Browser.of(Factory.user(:viewer, email: "me@example.com"))

    emails(viewer.api("GET", "/users?q=UNDER_SCORE")).should eq ["under_score@example.com"]
    emails(viewer.api("GET", "/users?q=%25")).should be_empty
    emails(viewer.api("GET", "/users?role=viewer")).should eq ["me@example.com"]
    emails(viewer.api("GET", "/users?status=disabled")).should eq ["off@example.com"]
    emails(viewer.api("GET", "/users?status=locked")).should eq ["locked@example.com"]
    emails(viewer.api("GET", "/users?status=active")).should_not contain "locked@example.com"
    viewer.api("GET", "/users?status=asleep").status_code.should eq 422
  end

  it "lets nobody reach above themselves" do
    boss = Factory.user(:super_admin)
    admin = Factory.user(:admin)
    browser = Browser.of(admin)
    path = "/users/#{boss.id}"
    [
      browser.api("DELETE", path),
      browser.api("PATCH", path, {email: "mine@example.com"}),
      browser.api("PUT", "#{path}/role", {role: "user"}),
      browser.api("POST", "#{path}/disable"),
      browser.api("POST", "#{path}/password-link"),
      browser.api("DELETE", "#{path}/two-factor"),
      browser.api("DELETE", "#{path}/sessions"),
      browser.api("PUT", "/users/#{admin.id}/role", {role: "super_admin"}),
      browser.api("PUT", "/users/#{Factory.user.id}/role", {role: "super_admin"}),
      browser.api("POST", "/users", {email: "x@example.com", name: "X", role: "super_admin"}),
    ].map(&.status_code).uniq.should eq [403]
    Authority::User.find!(boss.id!).email.should eq boss.email
    Mailbox.all.should be_empty
  end

  it "does not let someone past their own password" do
    admin = Factory.user(:admin)
    browser = Browser.of(admin)
    path = "/users/#{admin.id}"
    [
      browser.api("PATCH", path, {email: "new@example.com"}),
      browser.api("DELETE", "#{path}/two-factor"),
      browser.api("POST", "#{path}/password-link"),
      browser.api("DELETE", path),
      browser.api("POST", "#{path}/disable"),
    ].map(&.status_code).uniq.should eq [403]
  end

  it "manages the accounts below" do
    user = Factory.user
    theirs = Browser.of(user)
    admin = Browser.of(:admin)
    path = "/users/#{user.id}"
    admin.api("PATCH", path, {name: "New Name"}).json["name"].should eq "New Name"
    admin.api("PUT", "#{path}/role", {role: "viewer"}).json["role"].should eq "viewer"
    admin.api("DELETE", "#{path}/sessions").json["ended"].should eq 1
    theirs.api("GET", "/me").status_code.should eq 401
    admin.api("POST", "#{path}/disable").json["status"].should eq "disabled"
    admin.api("POST", "#{path}/password-link").status_code.should eq 409
    admin.api("POST", "#{path}/enable").json["status"].should eq "active"
    admin.api("POST", "#{path}/password-link").status_code.should eq 204
    Mailbox.newest.to.map(&.to_s).should eq [user.email]
    admin.api("DELETE", path).status_code.should eq 204
    admin.api("GET", path).status_code.should eq 404
    Factory.events("user.delete").first.actor_type.should eq "user"
  end

  it "ends one session of someone" do
    user = Factory.user
    theirs = Browser.of(user)
    admin = Browser.of(:admin)
    listed = admin.api("GET", "/sessions?user_id=#{user.id}").json["items"]
    listed.size.should eq 1
    admin.api("DELETE", "/sessions/#{listed[0]["id"]}").status_code.should eq 204
    theirs.api("GET", "/me").status_code.should eq 401
    admin.api("GET", "/sessions?user_id=#{user.id}").json["items"].size.should eq 0
  end
end
