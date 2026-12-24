module Authority
  # A device (a TV, a command line) that waits for a person to allow it on another screen.
  class DeviceCode
    include CQL::ActiveRecord::Model(String)
    db_context AuthorityDB, :device_codes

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
    property created_at : Time?
    property updated_at : Time?

    def initialize(@client_id : String, @device_digest : String, @user_code : String, @scopes : String,
                   @poll_interval : Int32, @expires_at : Time)
    end
  end
end
