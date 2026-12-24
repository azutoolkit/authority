module Authority::API
  # Which page of a list.
  module Paged
    MAX = 200

    @[Azu::Doc("How many to give, 1 to 200")]
    getter limit : Int32 = 50
    @[Azu::Doc("The next_cursor of the page before")]
    getter cursor : String?
  end

  struct UserListRequest
    include Azu::Request
    include Paged

    @[Azu::Doc("Part of the name or email")]
    getter q : String?
    getter role : String?
    @[Azu::Doc("active, locked, disabled or unverified")]
    getter status : String?
  end

  struct ClientListRequest
    include Azu::Request
    include Paged

    @[Azu::Doc("Part of the name, or the client id")]
    getter q : String?
    @[Azu::Doc("enabled or disabled")]
    getter status : String?
  end

  struct SessionListRequest
    include Azu::Request
    include Paged

    getter user_id : String?
  end

  struct AgentTokenListRequest
    include Azu::Request
    include Paged

    getter user_id : String?
  end

  struct ConsentListRequest
    include Azu::Request
    include Paged

    getter user_id : String?
    getter client_id : String?
  end

  # What to read of the audit log.
  module AuditFilter
    @[Azu::Doc("An action (user.role), or the start of one with a dot at the end (user.)")]
    getter action : String?
    getter outcome : String?
    getter actor_id : String?
    getter target_id : String?
    @[Azu::Doc("Part of the name of who did it or of what it was done to, or an address")]
    getter q : String?
    @[Azu::Doc("From this time on (RFC 3339)")]
    getter from : String?
    @[Azu::Doc("Before this time (RFC 3339)")]
    getter to : String?

    def search : AuditSearch
      AuditSearch.new(action.presence, outcome.presence, actor_id.presence, target_id.presence, q.presence,
        AuditSearch.time("from", from.presence), AuditSearch.time("to", to.presence))
    end
  end

  struct AuditListRequest
    include Azu::Request
    include Paged
    include AuditFilter
  end

  struct AuditExportRequest
    include Azu::Request
    include AuditFilter

    @[Azu::Doc("csv or json")]
    getter format : String = "csv"
    validate format, in: %w[csv json]
  end
end
