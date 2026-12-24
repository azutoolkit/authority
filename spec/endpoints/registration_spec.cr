require "../spec_helper"

private def open_sign_up : Nil
  Authority::Settings.change("sign_up", "true", Factory.actor(:super_admin))
end

private NEW = {"name" => "Grace", "email" => "grace@example.com", "password" => "a long enough password"}

describe "Accounts of people" do
  it "are not made here unless an administrator allows it" do
    browser = Browser.new
    browser.get("/sign-up").status_code.should eq 404
    browser.get("/sign-in").body.should_not contain "/sign-up"
  end

  it "are confirmed with a mailed link and a click" do
    open_sign_up
    browser = Browser.new
    browser.submit("/sign-up", NEW).location.should eq "/sign-in"
    user = Authority::User.with_email("grace@example.com").not_nil!
    user.role_level.should eq Authority::Role::User
    path = Mailbox.link

    browser.get(path).status_code.should eq 200
    Authority::User.find_by(id: user.id!).not_nil!.email_verified?.should be_false # a mail program opened the link
    browser.submit(path, {} of String => String)
    Authority::User.find_by(id: user.id!).not_nil!.email_verified?.should be_true
    browser.submit(path, {} of String => String)
    browser.get("/sign-in").body.should contain "no longer good"
  end

  it "are asked to confirm the address, and can have the link sent again" do
    user = Factory.user
    user.update_columns(email_verified_at: nil)
    browser = Browser.new
    browser.sign_in(user)
    page = browser.get("/verify-email")
    page.body.should contain "Send another link"
    browser.submit_page(page, {} of String => String, "/verify-email").location.should eq "/verify-email"
    browser.submit(Mailbox.link, {} of String => String, "/verify-email").location.should eq "/"
    browser.get("/verify-email").location.should eq "/"
  end

  it "do not show which addresses have one" do
    open_sign_up
    known = Factory.user
    answers = [known.email, "new@example.com"].map do |email|
      browser = Browser.new
      answer = browser.submit("/sign-up", NEW.merge({"email" => email}))
      {answer.status_code, answer.location, browser.get("/sign-in").body.match!(/role="status">([^<]*)</)[1]}
    end
    answers.uniq.size.should eq 1
    Mailbox.all.map(&.subject).should eq ["You already have an account", "Confirm your address"]
  end

  it "keep what was typed when the password is refused, but not the password" do
    open_sign_up
    browser = Browser.new
    browser.submit("/sign-up", NEW.merge({"password" => "short"})).location.should eq "/sign-up"
    page = browser.get("/sign-up").body
    page.should contain "grace@example.com"
    page.should contain %(role="alert")
    page.should_not contain "short\""
  end

  describe "with a forgotten password" do
    it "get a new one through the mail, which ends every session" do
      user = Factory.user
      elsewhere = Browser.new
      elsewhere.sign_in(user)
      browser = Browser.new
      browser.submit("/forgot-password", {"email" => user.email}).location.should eq "/sign-in"
      path = Mailbox.link
      browser.get(path).headers["Referrer-Policy"].should eq "no-referrer"

      browser.submit(path, {"password" => "short"}).location.should eq path # the link still works
      browser.submit(path, {"password" => "a new long password"}).location.should eq "/sign-in"
      browser.get(path).location.should eq "/forgot-password"
      elsewhere.get("/").location.should eq "/sign-in"
      browser.sign_in(user, "a new long password").location.should eq "/"
    end

    it "take the account from whoever made it before the address was confirmed" do
      user = Factory.user
      user.update_columns(email_verified_at: nil)
      Authority::Identity.new(user.id!, "github", "4242", "other@example.com").save!
      browser = Browser.new
      browser.submit("/forgot-password", {"email" => user.email})
      browser.submit(Mailbox.link, {"password" => "a new long password"})
      Authority::Identity.where(user_id: user.id!).exists?.should be_false
      Authority::User.find!(user.id!).email_verified?.should be_true
    end

    it "answer the same for an address nobody has, and send nothing" do
      browser = Browser.new
      browser.submit("/forgot-password", {"email" => "nobody@example.com"}).location.should eq "/sign-in"
      browser.get("/sign-in").body.should contain "If that address has an account"
      Mailbox.all.should be_empty
    end

    it "cannot use a link after an hour, or an older one" do
      with_fake_clock do |clock|
        user = Factory.user
        first = Authority::MailedLinks.issue(user, :reset_password)
        second = Authority::MailedLinks.issue(user, :reset_password)
        Authority::MailedLinks.find(first, :reset_password).should be_nil
        Authority::MailedLinks.find(second, :verify_email).should be_nil
        Authority::MailedLinks.find(second, :reset_password).should_not be_nil
        clock.advance(61.minutes)
        Authority::MailedLinks.use(second, :reset_password).should be_false
      end
    end

    it "do not get more than a few mails" do
      user = Factory.user
      browser = Browser.new
      7.times { browser.submit("/forgot-password", {"email" => user.email}).location.should eq "/sign-in" }
      Mailbox.all.size.should eq 5
    end
  end
end
