module Authority::API
  module Sessions
    struct IndexEndpoint
      include Azu::Endpoint(SessionListRequest, Azu::Response::Json(Page(SessionView)))
      include Served
      mcp_tool "sessions_list", description: "List who is signed in, or the sessions of one account"

      def call : Azu::Response::Json(Page(SessionView))
        query = Authority::Sessions.live
        session_list_request.user_id.presence.try { |id| query = query.where(user_id: id) }
        json(page_of(query, session_list_request) { |sessions| SessionView.list(sessions, context.signed_in.try(&.session)) })
      end
    end

    struct DeleteEndpoint
      include Azu::Endpoint(NoInput, Azu::Response::Empty)
      include Served

      def call : Azu::Response::Empty
        session = UserSession.find_by(id: params["id"]) || raise NotFound.new("There is no such session")
        Accounts.new(actor).end_session(account(session.user_id), session)
        nothing
      end
    end
  end
end
