module Authority
  struct Registrations::TokenRequest
    include Azu::Request

    getter token : String = ""
    getter return_to : String?
  end
end
