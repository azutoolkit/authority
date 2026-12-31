module Authority
  # Deletes what has expired and nobody will ask for again.
  module Housekeeping
    EVERY = 1.hour

    def self.run : Nil
      now = Azu::Clock.now
      TokenRevocation.where { expires_at < now }.delete_all
      DeviceCode.where { expires_at < now }.delete_all
      AccountToken.where { expires_at < now }.delete_all
      Sessions.prune
      AgentTokens.prune
      AgentRequests.prune
      DashboardAccess.prune
      SigningKeys.prune
    end

    # Runs now and then every hour, for as long as the process lives.
    def self.start : Nil
      spawn(name: "housekeeping") do
        loop do
          run
        rescue error
          Log.for("authority.housekeeping").error(exception: error) { "housekeeping failed, it runs again in an hour" }
        ensure
          sleep EVERY
        end
      end
    end
  end
end
