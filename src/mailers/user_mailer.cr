module Authority
  # The mail people get about their account. Sent by the worker (`authority worker`).
  class UserMailer < Azu::Mailer
    def verify_email(user : User, token : String) : Azu::Mail::Message
      message(user, "Confirm your address", "verify_email", link("/verify-email", token))
    end

    def already_registered(user : User) : Azu::Mail::Message
      message(user, "You already have an account", "already_registered", PublicAddress.join("/forgot-password"))
    end

    def reset_password(user : User, token : String) : Azu::Mail::Message
      message(user, "Set a new password", "reset_password", link("/reset-password", token))
    end

    private def message(user : User, subject : String, template : String, address : String) : Azu::Mail::Message
      mail to: Azu::Mail::Address.new(user.email), subject: subject, template: "mailers/user/#{template}",
        data: {"name" => user.name, "link" => address, "server" => PublicAddress.uri.host}
    end

    private def link(path : String, token : String) : String
      PublicAddress.join("#{path}?#{URI::Params.encode({"token" => token})}")
    end
  end
end
