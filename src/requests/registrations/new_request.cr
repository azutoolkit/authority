module Authority
  struct Registrations::NewRequest
    include Azu::Request

    getter return_to : String?
  end
end
