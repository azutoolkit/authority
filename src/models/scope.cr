module Authority
  # A scope an administrator added; the standard ones are in `Scopes::STANDARD`.
  class Scope
    include CQL::ActiveRecord::Model(String)
    db_context AuthorityDB, :scopes

    property name : String
    # What a person reads when an application asks for it
    property description : String
    property created_at : Time?
    property updated_at : Time?

    def initialize(@name : String, @description : String)
    end
  end
end
