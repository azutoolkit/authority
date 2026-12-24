module Authority
  struct Sessions::CreateRequest
    include Azu::Request

    getter email : String = ""
    getter password : String = ""
    getter return_to : String?
  end
end
