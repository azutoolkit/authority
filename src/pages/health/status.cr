module Authority::Health
  struct Status
    include JSON::Serializable

    getter status : String
    getter version : String
    # What was asked, and whether it answered
    getter checks : Hash(String, Bool)?

    def initialize(@status : String, @checks : Hash(String, Bool)? = nil)
      @version = VERSION
    end
  end
end
