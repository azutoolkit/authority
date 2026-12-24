require "pg"
require "azu/cql"

Azu::CQL.configure do |config|
  config.db = Azu::Env.fetch("DATABASE_URL", "postgres://localhost:5432/authority_#{Azu::CONFIG.env.to_s.underscore}")
  config.pool.size = Azu::Env.int("DATABASE_POOL_SIZE", 20)
end

# Initializers load before src/db/schema.cr, so the dashboard resolves the schema lazily.
Azu::CQL.attach { AuthorityDB }
