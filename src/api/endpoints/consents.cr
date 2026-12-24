module Authority::API
  module Consents
    struct IndexEndpoint
      include Azu::Endpoint(ConsentListRequest, Azu::Response::Json(Page(ConsentView)))
      include Served
      mcp_tool "permissions_list", description: "List what people allowed applications"

      def call : Azu::Response::Json(Page(ConsentView))
        query = Consent.where(revoked_at: nil)
        consent_list_request.user_id.presence.try { |id| query = query.where(user_id: id) }
        consent_list_request.client_id.presence.try { |id| query = query.where(client_id: id) }
        json(page_of(query, consent_list_request) { |consents| ConsentView.list(consents) })
      end
    end

    struct DeleteEndpoint
      include Azu::Endpoint(NoInput, Azu::Response::Empty)
      include Served

      def call : Azu::Response::Empty
        consent = Consent.find_by(id: params["id"]) || raise NotFound.new("There is no such consent")
        Authority::Consents.revoke(consent, actor)
        nothing
      end
    end
  end
end
