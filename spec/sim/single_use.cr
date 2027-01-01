# What may be used once is used once, however many ask at the same moment: a code and a refresh token, against a real
# PostgreSQL, in universes that differ in which request goes on next.
#
#   crystal build spec/sim/single_use.cr -Dazu_sim -o bin/single_use_sim
#   bin/single_use_sim --seeds 100              # every universe must hold
#   RACY=1 bin/single_use_sim --seeds 100       # a store that looks before it writes: must be caught
#   bin/single_use_sim --replay 0x...           # the timeline of one universe
#
# It empties the database named by .env.test, as the specs do.
ENV["CRYSTAL_ENV"] = "test"

require "azu/sim/postgres"
require "../boot/test_database"
require "../../src/authority"
require "../../src/db/migrate"
require "azu/testing"
require "../support/browser"
require "../support/factory"

# The mistake the store must not make, to show that the simulation finds it.
class Authority::OAuth::RevocationStore
  def consume(token_id : String, ttl : Time::Span) : Bool
    return previous_def unless ENV["RACY"]?
    return false if revoked?(token_id)
    revoke(token_id, ttl)
    true
  end
end

# The generator goes on from the last id it made, which would be another universe's.
module CQL::ULIDCompat
  def self.start_over : Nil
    @@latest = 0_u128
  end
end

module SingleUse
  ASKING = 4

  # How many got tokens for each code or refresh token
  class_getter winners = Hash(String, Int32).new(0)
  class_property! application : {Authority::Client, String}
  class_property code = ""
  class_property refresh_token = ""

  def self.start_over : Nil
    winners.clear
    AuthorityDB.exec("TRUNCATE users, clients, audit_events, settings, scopes, identity_providers, token_revocations CASCADE")
    Authority.redis.run("flush", &.flushdb)
    Authority::Settings.forget
    Authority::SigningKeys.forget
    CQL::ULIDCompat.start_over
  end

  # A code and a refresh token, got the way a person and an application get them.
  def self.prepare(client : Azu::Testing::Client) : Nil
    self.application = Factory.client
    browser = Browser.new(client)
    browser.sign_in(Factory.user)
    path = Factory.authorize_path(application.first)
    first = code_in(browser.submit(path, {"decision" => "approve"}))
    self.refresh_token = exchange(client, first).not_nil!["refresh_token"].as_s
    self.code = code_in(browser.get(path)) # allowed before, so nobody is asked
  end

  private def self.code_in(answer) : String
    URI::Params.parse(URI.parse(answer.location.to_s).query.to_s)["code"]
  end

  def self.clients(sim) : Array(Azu::Sim::Client)
    Array.new(ASKING) { sim.client(handlers: Browser.handlers) }
  end

  # Without faults somebody must win; with them the winner's answer may be the one that was lost.
  def self.won!(used : String) : Nil
    return if Azu::Sim.world?.try(&.faults.active?)
    raise "#{winners[used]} got tokens, not one" unless winners[used] == 1
  end

  def self.exchange(client, code : String)
    ask(client, code, {"grant_type" => "authorization_code", "code" => code, "redirect_uri" => Factory::APP,
                       "code_verifier" => Factory::VERIFIER})
  end

  def self.refresh(client, token : String)
    ask(client, token, {"grant_type" => "refresh_token", "refresh_token" => token})
  end

  private def self.ask(client, used : String, fields : Hash(String, String)) : JSON::Any?
    id, secret = application
    answer = client.post("/oauth/token", form: fields.merge({"client_id" => id.id!, "client_secret" => secret}))
    return unless answer.status_code == 200
    winners[used] += 1
    JSON.parse(answer.body)
  end
end

CQL::ActiveRecord::SecurePassword.cost = 4
Authority.migrate!
AuthorityDB.exec("TRUNCATE signing_keys") # those of another run are sealed with another key
Authority::SigningKeys.ring               # made outside the universes: OpenSSL draws it, not the seed
Authority::OAuth::Configuration.apply

Azu::Sim::Postgres.url = TestDatabase::URL
Azu::Sim.on_universe_start { |_| SingleUse.start_over }

Azu::Sim.setup { |sim| SingleUse.prepare(sim.client(handlers: Browser.handlers)) }

Azu::Sim.scenario "one code, asked for by many" do |sim|
  sim.concurrently(SingleUse.clients(sim)) { |client, _| SingleUse.exchange(client, SingleUse.code) }
  SingleUse.won!(SingleUse.code)
end

Azu::Sim.scenario "one refresh token, used by many" do |sim|
  successors = [] of String
  sim.concurrently(SingleUse.clients(sim)) do |client, _|
    SingleUse.refresh(client, SingleUse.refresh_token).try { |answer| successors << answer["refresh_token"].as_s }
  end
  SingleUse.won!(SingleUse.refresh_token)
  # Somebody used a spent token, so whoever holds the next one may be a thief
  still = !sim.world.faults.active? && SingleUse.refresh(sim.client(handlers: Browser.handlers), successors.first)
  raise "the family of a refresh token that was used twice still works" if still
end

Azu::Sim.invariant "used once" do
  twice = SingleUse.winners.count { |_, times| times > 1 }
  twice == 0 || "#{twice} code or refresh token gave tokens more than once"
end

Azu::Sim.main
