require "spec"

# Read by CQL and Azu when their configuration is first created, so it is set before the application is required.
ENV["CRYSTAL_ENV"] = "test"

require "./boot/test_database"
require "../src/authority"
require "../src/db/migrate"
require "../src/cli/command_line"
require "azu/testing"
require "./support/**"

# The lowest cost bcrypt takes: the specs check the rules, not the hash.
CQL::ActiveRecord::SecurePassword.cost = 4

Spec.before_suite { Authority.migrate! }

Spec.before_each do
  AuthorityDB.exec("TRUNCATE users, user_sessions, audit_events, settings CASCADE")
  Authority::Settings.forget
end
