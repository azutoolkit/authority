module Authority
  struct Devices::CreateEndpoint
    include Azu::Endpoint(Devices::CreateRequest, Azu::Response::Empty)
    include BrowserEndpoint

    post "/device/decision"

    def call : Azu::Response::Empty
      user = signed_in!.user
      go_to("/verify-email?return_to=/device") unless user.email_verified?
      allow = create_request.decision == "allow"
      or_back_to("/device") do
        approvals = DeviceApprovals.new(user, context.actor)
        device = approvals.find(create_request.user_code)
        raise Invalid.new("code", "has expired. Start again on the device") unless device && approvals.decide(device, allow)
      end
      context.flash["notice"] = allow ? "Done. You can go back to your device." : "The device was refused."
      redirect to: "/", status: 303
    end
  end
end
