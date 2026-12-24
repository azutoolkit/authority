module Authority
  struct SecondFactors::CreateRequest
    include Azu::Request

    getter code : String = ""
    getter return_to : String?
  end
end
