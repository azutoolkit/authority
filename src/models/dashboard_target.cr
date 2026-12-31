require "./record"

module Authority
  # A deployed application whose dev dashboard may be looked at, once somebody approved it.
  class DashboardTarget
    include Record

    # What people call it: `ledger-production`
    property name : String
    # The address the deployment calls itself by, and the audience of the tokens for it
    property resource : String
    # The longest one approval lasts
    property max_minutes : Int32
    property disabled_at : Time?
    property created_at : Time?
    property updated_at : Time?

    def initialize(@name : String, @resource : String, @max_minutes : Int32)
    end

    def enabled? : Bool
      disabled_at.nil?
    end
  end
end
