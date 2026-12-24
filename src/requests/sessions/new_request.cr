module Authority
  struct Sessions::NewRequest
    include Azu::Request

    getter return_to : String?
    # Shows the form to someone who is signed in, because an application asked them to prove it again
    getter? again : Bool = false
  end
end
