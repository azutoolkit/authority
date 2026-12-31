module Authority
  # Lets a person who is signed in allow or refuse a device that shows a short code (RFC 8628).
  class DeviceApprovals
    # Codes a person may try in `WINDOW`: guessing somebody else's would take ages
    ATTEMPTS = 10
    WINDOW   = 15.minutes

    def initialize(@user : User, @actor : Actor)
    end

    # The device that shows *code*, when it still waits for an answer.
    def find(code : String) : DeviceCode?
      Attempts.count!("device", @user.id, ATTEMPTS, WINDOW)
      normalized = Authly::DeviceCode.normalize_user_code(code) || return
      now = Azu::Clock.now
      row = DeviceCode.where(user_code: normalized, approved_at: nil, denied_at: nil).where { expires_at > now }.first
      row if row && client(row)
    end

    # False when somebody decided already or the code expired in the meantime.
    def decide(device : DeviceCode, allow : Bool) : Bool
      client = client(device) || return false
      raise Forbidden.new("Somebody else has to approve this: say why you ask") if allow && DashboardAccess.device?(device)
      DeviceCode.transaction do
        won = answer(device, allow ? :approved_at : :denied_at)
        # In the same step, so that the device never holds a token without it
        Consents.grant(@user, client, WordList.parse(device.scopes), @actor) if won && allow
        won
      end || false
    end

    # The application of the device, when it is registered to sign people in this way.
    private def client(device : DeviceCode) : Client?
      Client.enabled(device.client_id).try { |found| found if found.may_use?(Clients::DEVICE_GRANT) }
    end

    private def answer(device : DeviceCode, column : Symbol) : Bool
      now = Azu::Clock.now
      Claim.won?(AuthorityDB.update.table(:device_codes).set({column => now, :user_id => @user.id} of Symbol => DB::Any)
        .where(id: device.id!, approved_at: nil, denied_at: nil).where { device_codes.expires_at > now })
    end
  end
end
