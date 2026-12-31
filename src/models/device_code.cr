require "./record"

module Authority
  # A device (a TV, a command line) that waits for a person to allow it on another screen.
  class DeviceCode
    include Record

    property client_id : String
    property user_id : String?
    @[JSON::Field(ignore: true)]
    property device_digest : String
    property user_code : String
    property scopes : String
    property poll_interval : Int32
    property last_polled_at : Time?
    property approved_at : Time?
    property denied_at : Time?
    property expires_at : Time
    # What the device wants a token for, and the key only it holds, when it named them
    property resource : String?
    property dpop_jkt : String?
    # The request to look at a dashboard this device waits for (`DashboardAccess`)
    property dashboard_request_id : String?
    property created_at : Time?
    property updated_at : Time?

    def initialize(@client_id : String, @device_digest : String, @user_code : String, @scopes : String,
                   @poll_interval : Int32, @expires_at : Time)
    end
  end
end
