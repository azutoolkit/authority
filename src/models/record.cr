module Authority
  # What every model includes: a CQL model with a ULID key, kept in `AuthorityDB`. Its table is the plural of the class
  # name (`AgentToken` => `:agent_tokens`).
  #
  # CQL finds the schema of a model by itself only when it is declared with `CQL::Schema.define`; ours is declared with
  # `Azu::CQL.schema`, so it is named here, once.
  module Record
    macro included
      include CQL::ActiveRecord::Model(String)
      db_context schema: ::AuthorityDB
    end
  end
end
