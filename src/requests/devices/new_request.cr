module Authority
  struct Devices::NewRequest
    include Azu::Request

    # Filled in by the address a device shows as a QR code
    getter user_code : String = ""
  end
end
