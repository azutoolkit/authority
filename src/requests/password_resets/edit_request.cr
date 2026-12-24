module Authority
  struct PasswordResets::EditRequest
    include Azu::Request

    getter token : String = ""
  end
end
