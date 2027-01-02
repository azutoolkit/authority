module Authority
  # Writes down who looks at this server through Azu's remote dashboard (`azu/dev/remote`), which is off unless
  # `REMOTE_DASHBOARD_PEOPLE` lists somebody, and what they change where `REMOTE_DASHBOARD_EDIT` allows it. Azu calls this before it
  # shows or changes anything, and does neither when it raises.
  module DashboardSessions
    alias Event = Azu::Instrumentation::AuditEvent

    # While the dashboard is off Azu is not asked for audit events at all: it would make one for every write request.
    def self.install(config : Azu::Configuration) : Nil
      dashboard = config.remote_dashboard
      return unless dashboard.enabled?
      # the deployment is the address that its tokens name, and `azu connect authority` finds it
      dashboard.url = PublicAddress.to_s if dashboard.url.empty?
      dashboard.app_name = "Authority" unless ENV["REMOTE_DASHBOARD_APP"]?.presence
      config.on_audit { |event| record(event) }
    end

    def self.record(event : Event) : Nil
      case event.action
      when "dashboard.session_start" then started(event)
      when "dashboard.session_end"   then ended(event)
      when "dashboard.change"        then changing(event)
      when "dashboard.change_result" then changed(event)
      end
    end

    private def self.started(event : Event) : Nil
      said = event.details
      Audit.record!("dashboard.open", actor(event), target(event), detail: {
        approver: said["approver"], approver_key: said["approver_key"], person_key: said["person_key"],
        approval: said["approval"], reason: Audit.clean(said["reason"]), ticket: Audit.clean(said["ticket"]?),
      })
    end

    private def self.ended(event : Event) : Nil
      Audit.record("dashboard.close", actor(event), target(event), detail: {because: event.error_code})
    end

    # Before the change is made.
    private def self.changing(event : Event) : Nil
      said = event.details
      Audit.record!("dashboard.change", actor(event), change(event), "pending", {
        kind: said["kind"], what: Audit.clean(said["what"]), signed_by: said["signed_by"], signed_key: said["signed_key"], visit: event.request_id,
      })
    end

    private def self.changed(event : Event) : Nil
      Audit.record("dashboard.change_result", actor(event), change(event), event.outcome.succeeded? ? "ok" : "failed", {because: event.error_code})
    end

    private def self.change(event : Event) : Audit::Target
      Audit::Target.new("dashboard_change", event.details["change"])
    end

    # Named in `REMOTE_DASHBOARD_PEOPLE`, which need not be somebody with an account here.
    private def self.actor(event : Event) : Actor
      Actor.new("operator", name: event.principal.try(&.id), ip: event.client_address)
    end

    # The visit: its opening and its end name the same one.
    private def self.target(event : Event) : Audit::Target
      Audit::Target.new("dashboard_session", event.request_id)
    end
  end
end
