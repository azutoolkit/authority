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

Spec.before_suite do
  Authority.migrate!
  AuthorityDB.exec("TRUNCATE signing_keys") # a run that was stopped may have left some
  Authority::SigningKeys.ring               # made once: it takes a moment
  Authority::OAuth::Configuration.apply
end

Spec.before_each do
  # Everything but the signing keys, which a spec that adds one drops. The other tables hang off these
  AuthorityDB.exec("TRUNCATE users, clients, dashboard_targets, audit_events, settings, scopes, identity_providers, token_revocations CASCADE")
  Authority::Settings.forget
  Authority::DashboardTargets.forget
  Azu::Mail.clear_deliveries
  Authority.redis.run("flush") { |redis| redis.flushdb } # database 9, see .env.test
end
