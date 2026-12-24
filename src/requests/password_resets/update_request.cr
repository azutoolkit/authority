module Authority
  struct PasswordResets::UpdateRequest
    include Azu::Request

    getter token : String = ""
    getter password : String = ""
  end
end
