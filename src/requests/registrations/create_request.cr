module Authority
  struct Registrations::CreateRequest
    include Azu::Request

    getter name : String = ""
    getter email : String = ""
    getter password : String = ""
    getter return_to : String?
  end
end
