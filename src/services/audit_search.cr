module Authority
  # Which events of the audit log someone asks for.
  record AuditSearch,
    action : String? = nil,
    outcome : String? = nil,
    actor_id : String? = nil,
    target_id : String? = nil,
    text : String? = nil,
    from : Time? = nil,
    to : Time? = nil do
    def self.time(field : String, text : String?) : Time?
      Time.parse_rfc3339(text) if text
    rescue Time::Format::Error
      raise Invalid.new(field, "must be a time such as 2026-01-31T00:00:00Z")
    end

    def query
      found = AuditEvent.query
      if name = action
        found = name.ends_with?('.') ? found.where { action.starts_with(name) } : found.where(action: name)
      end
      {outcome: outcome, actor_id: actor_id, target_id: target_id}.each do |column, value|
        next unless value
        case column
        when :outcome  then found = found.where(outcome: value)
        when :actor_id then found = found.where(actor_id: value)
        else                found = found.where(target_id: value)
        end
      end
      from.try { |time| found = found.where { created_at >= time } }
      to.try { |time| found = found.where { created_at < time } }
      text.try do |words|
        pattern = SearchText.pattern(words)
        found = found.where { actor_name.ilike(pattern) | agent_name.ilike(pattern) | target_name.ilike(pattern) | (ip == words) }
      end
      found
    end

    # Yields the events in order, newest first, without holding them all.
    def each(max : Int32, &) : Nil
      left, last = max, nil.as(String?)
      while left > 0
        batch = query.order_by(id: :desc).limit({left, 500}.min)
        last.try { |cursor| batch = batch.where { id < cursor } }
        events = batch.all
        events.each { |event| yield event }
        return if events.size < 500
        left -= events.size
        last = events.last.id
      end
    end
  end

  # What a person types into a search field, for ILIKE: its own wildcards mean nothing.
  module SearchText
    def self.pattern(text : String) : String
      "%#{text.strip.delete('\0').gsub(/[\\%_]/) { |sign| "\\#{sign}" }}%"
    end
  end
end
