module Authority
  # The deployment a device wants to look at, and what the person has open for it already.
  record Devices::Dashboard, target : DashboardTarget, standing : DashboardRequest?

  # Asks whether a device may act for the person.
  struct Devices::ShowPage
    include BrowserPage

    def initialize(@email : String, @client : Client, @scopes : Hash(String, String), @user_code : String, @dashboard : Devices::Dashboard? = nil)
    end

    def render_html : String
      view data: {"email" => @email, "application" => @client.name, "homepage" => @client.homepage_uri,
                  "scopes" => @scopes.values, "user_code" => @user_code, "dashboard" => dashboard}
    end

    private def dashboard : Hash(String, String | Int32)?
      return unless asked = @dashboard
      standing = asked.standing
      {
        "target" => asked.target.name, "max_minutes" => asked.target.max_minutes, "min_minutes" => DashboardTargets::MINUTES.begin,
        "minutes" => {DashboardAccess::DEFAULT, asked.target.max_minutes}.min,
        "standing" => standing.try(&.status) || "",
        "until" => standing.try { |request| (request.ends_at || request.expires_at).to_utc.to_s("%H:%M UTC") } || "",
        "reason_min" => DashboardAccess::REASON.begin, "reason_max" => DashboardAccess::REASON.end,
      } of String => String | Int32
    end
  end
end
