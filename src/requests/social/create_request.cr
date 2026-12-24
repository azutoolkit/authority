module Authority
  struct Social::CreateRequest
    include Azu::Request

    getter provider : String = ""
    getter return_to : String?
  end
end
