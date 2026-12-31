module Authority::OAuth
  # Devices waiting for a person. The device's own code is kept as a digest; the short code a person types is not a
  # secret on its own, because only someone who is signed in can use it (`DeviceApprovals`).
  class DeviceCodeDirectory
    include Authly::DeviceCodeStore

    def store(device_code : String, data : Authly::DeviceCodeData)
      row = DeviceCode.new(data.client_id, Digests.of(device_code), data.user_code, data.scope, data.interval, data.expires_at)
      row.resource, row.dpop_jkt = data.resources.try(&.join(' ')), data.dpop_jkt
      row.save!
    end

    # nil once it expired, and when the account that allowed it or the application may no longer do this. Authly does not
    # ask whether the application was registered for the grant.
    def fetch(device_code : String) : Authly::DeviceCodeData?
      row = DeviceCode.find_by(device_digest: Digests.of(device_code)) || return
      return if row.expires_at <= Azu::Clock.now
      return unless Client.enabled(row.client_id).try(&.may_use?(Clients::DEVICE_GRANT))
      approved_at, user_id = row.approved_at, row.user_id
      return if approved_at && user_id && !Consents.stands?(user_id, row.client_id, approved_at)
      ends_at = nil
      if approved_at && DashboardAccess.device?(row)
        # Whatever says here that it is approved, a dashboard needs the word of somebody else
        ends_at = DashboardAccess.approved(row).try(&.ends_at) || return
      end

      Authly::DeviceCodeData.new(device_code, row.user_code, row.client_id, row.scopes, row.expires_at, row.poll_interval,
        verified: !approved_at.nil?, user_id: user_id, last_polled_at: row.last_polled_at, denied: !row.denied_at.nil?,
        resources: row.resource.try { |list| WordList.parse(list) }, token_expires_at: ends_at, dpop_jkt: row.dpop_jkt)
    end

    # Authly's own approval page asks this; ours takes its place.
    def fetch_by_user_code(user_code : String) : Authly::DeviceCodeData?
      nil
    end

    # Called at every poll with what was read before it. Only the pace is written: the decision may have been made in
    # between, and writing it back would undo it.
    def update(device_code : String, data : Authly::DeviceCodeData)
      DeviceCode.where(device_digest: Digests.of(device_code))
        .update_all(last_polled_at: data.last_polled_at, poll_interval: data.interval)
    end

    def delete(device_code : String)
      DeviceCode.where(device_digest: Digests.of(device_code)).delete_all
    end
  end
end
