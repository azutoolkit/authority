# What may happen once happens once, however many ask at the same moment: a code, a refresh token and the answer to a
# request to look at production, against a real PostgreSQL, in universes that differ in which request goes on next.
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
require "../support/dashboards"

# The mistake the store must not make, to show that the simulation finds it.
class Authority::OAuth::RevocationStore
  def consume(token_id : String, ttl : Time::Span) : Bool
    return previous_def unless ENV["RACY"]?
    return false if revoked?(token_id)
    revoke(token_id, ttl)
    true
  end
end

class Authority::DashboardAccess
  private def answer(request : DashboardRequest, columns : Hash(Symbol, DB::Any)) : Bool
    return previous_def unless ENV["RACY"]?
    return false unless DashboardRequest.find!(request.id!).waiting?
    DashboardRequest.where(id: request.id!).update_all(approved_at: Azu::Clock.now, ends_at: 1.hour.from_now)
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
  class_property! request : Authority::DashboardRequest
  class_getter approvers = [] of Authority::User

  def self.start_over : Nil
    winners.clear
    approvers.clear
    AuthorityDB.exec("TRUNCATE users, clients, dashboard_targets, audit_events, settings, scopes, identity_providers, token_revocations CASCADE")
    Authority.redis.run("flush", &.flushdb)
    Authority::Settings.forget
    Authority::DashboardTargets.forget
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
    self.request = ask_for_production
  end

  # Somebody waits for an answer, and several people may give it.
  private def self.ask_for_production : Authority::DashboardRequest
    asker = Factory.user
    ASKING.times { approvers << Factory.with_two_factor(Factory.user) }
    Factory.target([asker], approvers)
    device = Authority::DeviceCode.new(Factory.dashboard_client.id!, "digest", "BCDF-GHJK", "dashboard:observe", 5, 15.minutes.from_now)
    device.resource = Factory::RESOURCE
    device.save!
    Authority::DashboardAccess.new(Authority::Actor.user(asker)).ask(asker, device, "Checkout answers 500", nil, 60)
  end

  # Half of them approve, half refuse.
  def self.decide(index : Int32) : Nil
    access = Authority::DashboardAccess.new(Authority::Actor.user(approvers[index]))
    index.even? ? access.approve(request) : access.refuse(request)
    winners[request.id!] += 1
  rescue Authority::Conflict
  rescue error : DB::Error | PQ::PQError # a fault: over HTTP it would be a 500, and whoever clicked would not know
    raise error unless Azu::Sim.world?.try(&.faults.active?)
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
    raise "#{winners[used]} won, not one" unless winners[used] == 1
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

Azu::Sim.scenario "one request to look at production, answered by many" do |sim|
  sim.concurrently(SingleUse::ASKING) { |index| SingleUse.decide(index) }
  SingleUse.won!(SingleUse.request.id!)
end

Azu::Sim.invariant "used once" do
  twice = SingleUse.winners.count { |_, times| times > 1 }
  twice == 0 || "#{twice} code, refresh token or request was used more than once"
end

Azu::Sim.main
