module Authority
  struct Devices::CreateRequest
    include Azu::Request

    getter user_code : String = ""
    # "allow" or "refuse"; without one the person is asked
    getter decision : String = ""
  end
end
