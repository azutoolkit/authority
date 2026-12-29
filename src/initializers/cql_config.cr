require "pg"
require "azu/cql"

Azu::CQL.configure do |config|
  config.db = Azu::Env.fetch("DATABASE_URL", "postgres://localhost:5432/authority_#{Azu::CONFIG.env.to_s.underscore}")
  config.pool.size = Azu::Env.int("DATABASE_POOL_SIZE", 20)
end

# For the development dashboard only: initializers load before src/db/schema.cr, so it gets the schema when it first needs
# it. The models get theirs from `Authority::Record` (src/models/record.cr).
Azu::CQL.attach { AuthorityDB }
