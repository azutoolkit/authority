# Makes the test database when there is none. Required before the application, whose schema connects as it is built.
require "azu/env"
Azu::Env.load_all
require "pg"
require "cql"

module TestDatabase
  URL = ENV["DATABASE_URL"]

  unless URL.partition('?').first.ends_with?("_test")
    raise "The specs empty their database, and DATABASE_URL does not name one ending in _test"
  end
  CQL::Database.create(URL, :postgres)
end
