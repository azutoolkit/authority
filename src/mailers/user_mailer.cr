module Authority
  # The mail people get about their account. Sent by the worker (`authority worker`).
  class UserMailer < Azu::Mailer
    # The site's templates and sender, also when the API, an app of its own, sends it
    def initialize
      super(Azu::CONFIG)
    end

    def verify_email(user : User, token : String) : Azu::Mail::Message
      message(user, "Confirm your address", "verify_email", link("/verify-email", token))
    end

    def already_registered(user : User) : Azu::Mail::Message
      message(user, "You already have an account", "already_registered", PublicAddress.join("/forgot-password"))
    end

    def reset_password(user : User, token : String) : Azu::Mail::Message
      message(user, "Set a new password", "reset_password", link("/reset-password", token))
    end

    def invitation(user : User, token : String) : Azu::Mail::Message
      message(user, "You have an account at #{PublicAddress.uri.host}", "invitation", link("/reset-password", token))
    end

    # To the address the account had before.
    def email_changed(user : User, before : String) : Azu::Mail::Message
      message(user, "The address of your account changed", "email_changed", PublicAddress.to_s, to: before)
    end

    private def message(user : User, subject : String, template : String, address : String, to : String = user.email) : Azu::Mail::Message
      mail to: Azu::Mail::Address.new(to), subject: subject, template: "mailers/user/#{template}",
        data: {"name" => user.name, "email" => user.email, "link" => address, "server" => PublicAddress.uri.host}
    end

    private def link(path : String, token : String) : String
      PublicAddress.join("#{path}?#{URI::Params.encode({"token" => token})}")
    end
  end
end
