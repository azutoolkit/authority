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

    # To someone who may approve: *asker* wants to look at production.
    def dashboard_asked(approver : User, asker : User, target : DashboardTarget, request : DashboardRequest) : Azu::Mail::Message
      message(approver, "#{asker.email} asks to look at #{target.name}", "dashboard_asked", PublicAddress.join("/ui/production-access"),
        more: {"asker" => asker.email, "target" => target.name, "reason" => request.reason, "ticket" => request.ticket.to_s,
               "minutes" => request.minutes.to_s, "until" => request.expires_at.to_utc.to_s("%Y-%m-%d %H:%M UTC")})
    end

    # What became of it; *ends_at* when they were let in.
    def dashboard_decided(user : User, target : DashboardTarget, by : String, ends_at : Time?) : Azu::Mail::Message
      subject = ends_at ? "You may look at #{target.name}" : "You may not look at #{target.name}"
      message(user, subject, "dashboard_decided", PublicAddress.join("/ui/production-access"),
        more: {"target" => target.name, "by" => by, "ends_at" => ends_at.try(&.to_utc.to_s("%Y-%m-%d %H:%M UTC")).to_s})
    end

    private def message(user : User, subject : String, template : String, address : String, to : String = user.email,
                        more : Hash(String, String) = {} of String => String) : Azu::Mail::Message
      mail to: Azu::Mail::Address.new(to), subject: subject, template: "mailers/user/#{template}",
        data: {"name" => user.name, "email" => user.email, "link" => address, "server" => PublicAddress.uri.host}.merge(more)
    end

    private def link(path : String, token : String) : String
      PublicAddress.join("#{path}?#{URI::Params.encode({"token" => token})}")
    end
  end
end
