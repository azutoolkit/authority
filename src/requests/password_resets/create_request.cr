module Authority
  struct PasswordResets::CreateRequest
    include Azu::Request

    getter email : String = ""
  end
end
