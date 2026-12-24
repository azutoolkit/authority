require "../spec_helper"

private def run(*arguments : String, password : String? = Factory::PASSWORD) : {Int32, String, String}
  output, errors = IO::Memory.new, IO::Memory.new
  ENV["AUTHORITY_ACCOUNT_PASSWORD"] = password
  code = Authority::CommandLine.new(IO::Memory.new, output, errors).run(arguments.to_a)
  {code, output.to_s, errors.to_s}
ensure
  ENV.delete("AUTHORITY_ACCOUNT_PASSWORD")
end

describe Authority::CommandLine do
  it "makes the first account a super admin and the next one a user" do
    run("accounts:create", "ada@example.com", "Ada")[0].should eq 0
    run("accounts:create", "bob@example.com", "Bob")[0].should eq 0
    Authority::User.with_email("ada@example.com").not_nil!.role.should eq "super_admin"
    Authority::User.with_email("bob@example.com").not_nil!.role.should eq "user"
  end

  it "takes a role, on either side of the task" do
    run("--role", "viewer", "accounts:create", "ada@example.com", "Ada")[0].should eq 0
    run("accounts:role", "ada@example.com", "admin")[0].should eq 0
    Authority::User.with_email("ada@example.com").not_nil!.role.should eq "admin"
  end

  # 1.4.5 seeded an administrator whose password was the same everywhere.
  it "makes no account without a password of its own" do
    code, _, errors = run("accounts:create", "ada@example.com", "Ada", password: nil)
    code.should eq 1
    errors.should contain "AUTHORITY_ACCOUNT_PASSWORD"
    Authority::User.count.should eq 0
  end

  it "refuses what it does not know instead of starting anything" do
    run("accounts:destroy")[0].should eq 2
    run("accounts:create", "ada@example.com")[0].should eq 2
    run("accounts:unlock", "nobody@example.com")[0].should eq 1
    run("--help")[1].should contain "accounts:create"
  end
end
