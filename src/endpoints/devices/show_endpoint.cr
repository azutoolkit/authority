module Authority
  struct Devices::ShowEndpoint
    include Azu::Endpoint(Devices::CreateRequest, Devices::ShowPage)
    include BrowserEndpoint

    post "/device"

    def call : Devices::ShowPage
      user = signed_in!.user
      go_to("/verify-email?return_to=/device") unless user.email_verified?
      or_back_to("/device") do
        device = DeviceApprovals.new(user, context.actor).find(create_request.user_code)
        client = device.try { |found| Client.enabled(found.client_id) }
        raise Invalid.new("code", "is not known, or has expired. Look at the device again") unless device && client
        Devices::ShowPage.new(user.email, client, Scopes.describe(WordList.parse(device.scopes)), device.user_code, dashboard(device))
      end
    end

    # What to ask when the device wants to look at a deployment, which its owner cannot allow alone.
    private def dashboard(device : DeviceCode) : Devices::Dashboard?
      return unless DashboardAccess.device?(device)
      access = DashboardAccess.new(context.actor)
      target = access.target(device)
      Devices::Dashboard.new(target, access.standing(device, target))
    end
  end
end
