# What a listed person may run on a deployed server from the development dashboard in edit mode (`azu connect authority --edit`).
# Both are safe to repeat, and the services they call check and record as for anybody else.
module Authority
  # From the dashboard of a deployed server, the log has who signed for it in the `dashboard.change` right before.
  private OPERATOR = Actor.new("operator", Role::SuperAdmin, name: "a task for production")

  task "housekeeping:run", "Deletes the sessions, codes and keys that have expired, and what agents asked for over 30 days ago, as the worker does every hour", remote: true do |task|
    Housekeeping.run
    task.puts "Deleted what has expired."
  end

  task "accounts:unlock", "Lifts the lock that failed sign-ins put on an account", args: ["email"], remote: true do |task|
    email = task["email"]
    user = User.with_email(email) || raise NotFound.new("There is no account for #{email}")
    Accounts.new(OPERATOR).unlock(user)
    task.puts "Unlocked #{user.email}"
  end
end
