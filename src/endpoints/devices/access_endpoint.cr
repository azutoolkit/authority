module Authority
  # Asks somebody else to let the person look at the dashboard of a deployment, or connects the device to an approval
  # they have.
  struct Devices::AccessEndpoint
    include Azu::Endpoint(Devices::AccessRequest, Azu::Response::Empty)
    include BrowserEndpoint

    post "/device/access"

    def call : Azu::Response::Empty
      user = signed_in!.user
      go_to("/verify-email?return_to=/device") unless user.email_verified?
      or_back_to("/device") do
        device = DeviceApprovals.new(user, context.actor).find(access_request.user_code)
        raise Invalid.new("code", "has expired. Start again on the device") unless device && DashboardAccess.device?(device)
        context.flash["notice"] = answer(user, device)
      end
      redirect to: "/", status: 303
    end

    private def answer(user : User, device : DeviceCode) : String
      access = DashboardAccess.new(context.actor)
      if access_request.decision == "continue"
        return "Done. Your command line goes on." if access.go_on(user, device).active?
        return "Your command line waits for the answer to your request."
      end
      access.ask(user, device, access_request.reason, access_request.ticket, access_request.minutes)
      "Asked. Leave your command line running: it goes on once somebody approves."
    end
  end
end
