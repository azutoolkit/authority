require "csv"

module Authority::API
  # The audit log as a file, newest first, written while it is read.
  module AuditExport
    MAX_ROWS = 100_000
    COLUMNS  = %w[id created_at action outcome actor_type actor_id actor_name agent_id agent_name target_type target_id target_name ip request_id detail]

    def self.csv(search : AuditSearch, output : IO) : Nil
      output << CSV.build(&.row(COLUMNS))
      search.each(MAX_ROWS) do |event|
        output << CSV.build(&.row(cells(event).map { |cell| defused(cell) }))
      end
    end

    def self.json(search : AuditSearch, output : IO) : Nil
      output << '['
      first = true
      search.each(MAX_ROWS) do |event|
        output << ',' unless first
        first = false
        output << AuditEventView.new(event).to_json
      end
      output << ']'
    end

    private def self.cells(event : AuditEvent) : Array(String)
      [event.id, event.created_at.try(&.to_rfc3339), event.action, event.outcome, event.actor_type, event.actor_id,
       event.actor_name, event.agent_id, event.agent_name, event.target_type, event.target_id, event.target_name, event.ip, event.request_id,
       event.detail.try(&.to_json)].map(&.to_s)
    end

    # A cell that starts like a formula would run as one in a spreadsheet.
    private def self.defused(cell : String) : String
      cell.starts_with?(/[=+\-@\t\r]/) ? "'#{cell}" : cell
    end
  end
end
