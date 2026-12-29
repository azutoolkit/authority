require "./record"

module Authority
  # A scope an administrator added; the standard ones are in `Scopes::STANDARD`.
  class Scope
    include Record

    property name : String
    # What a person reads when an application asks for it
    property description : String
    property created_at : Time?
    property updated_at : Time?

    def initialize(@name : String, @description : String)
    end
  end
end
