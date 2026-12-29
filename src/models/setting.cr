require "./record"

module Authority
  class Setting
    include Record

    property name : String
    property value : String
    property updated_by : String?
    property created_at : Time?
    property updated_at : Time?

    def initialize(@name : String, @value : String, @updated_by : String? = nil)
    end
  end
end
