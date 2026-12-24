module Authority::API
  module AuditEvents
    struct IndexEndpoint
      include Azu::Endpoint(AuditListRequest, Azu::Response::Json(Page(AuditEventView)))
      include Served
      mcp_tool "audit_list", description: "Read the audit log, newest first"

      def call : Azu::Response::Json(Page(AuditEventView))
        json(page_of(audit_list_request.search.query, audit_list_request) { |events| events.map { |event| AuditEventView.new(event) } })
      end
    end

    struct ExportEndpoint
      include Azu::Endpoint(AuditExportRequest, Azu::Response::Stream)
      include Served

      def call : Azu::Response::Stream
        search, csv = audit_export_request.search, audit_export_request.format == "csv"
        Audit.record("audit.export", actor, detail: {format: audit_export_request.format})
        name = "audit-#{Azu::Clock.now.to_utc.to_s("%Y%m%dT%H%M%SZ")}.#{csv ? "csv" : "json"}"
        context.response.headers["Content-Disposition"] = %(attachment; filename="#{name}")
        Azu::Response::Stream.new(csv ? "text/csv" : "application/json") do |sink|
          csv ? AuditExport.csv(search, sink) : AuditExport.json(search, sink)
        end
      end
    end
  end
end
