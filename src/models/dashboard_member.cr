require "./record"

module Authority
  # What a person may do about one target: ask to look at it, approve what others ask, or both.
  class DashboardMember
    include Record

    property target_id : String
    property user_id : String
    property? may_ask : Bool
    property? may_approve : Bool
    property created_at : Time?
    property updated_at : Time?

    def initialize(@target_id : String, @user_id : String, @may_ask : Bool, @may_approve : Bool)
    end
  end
end
