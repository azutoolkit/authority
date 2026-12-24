module Authority
  struct SecondFactors::NewRequest
    include Azu::Request

    getter return_to : String?
  end
end
