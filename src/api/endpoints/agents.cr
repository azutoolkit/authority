module Authority::API
  # Agents: the tokens people made for them, and the changes that wait for a person.
  module Agents
    struct TokensEndpoint
      include Azu::Endpoint(AgentTokenListRequest, Azu::Response::Json(Page(AgentTokenView)))
      include Served

      def call : Azu::Response::Json(Page(AgentTokenView))
        query = AgentToken.where(revoked_at: nil)
        agent_token_list_request.user_id.presence.try { |id| query = query.where(user_id: id) }
        json(page_of(query, agent_token_list_request) { |tokens| AgentTokenView.list(tokens) })
      end
    end

    struct CreateTokenEndpoint
      include Azu::Endpoint(AgentTokenRequest, Azu::Response::Json(AgentTokenSecretView))
      include Served

      def call : Azu::Response::Json(AgentTokenSecretView)
        form = agent_token_request
        Reauthentication.check!(current, form.password)
        access = AgentAccess.parse?(form.access) || raise Invalid.new("access", "must be read or write")
        token, text = AgentTokens.new(actor).create(current.user, form.name, access, form.days)
        status 201
        json(AgentTokenSecretView.new(token, current.user, text))
      end
    end

    struct RevokeOwnTokenEndpoint
      include Azu::Endpoint(NoInput, Azu::Response::Empty)
      include Served

      def call : Azu::Response::Empty
        token = AgentToken.find_by(id: params["id"], user_id: current.user.id!) || raise NotFound.new("You have no such token")
        AgentTokens.new(actor).revoke(token)
        nothing
      end
    end

    struct RevokeTokenEndpoint
      include Azu::Endpoint(NoInput, Azu::Response::Empty)
      include Served

      def call : Azu::Response::Empty
        token = AgentToken.find_by(id: params["id"]) || raise NotFound.new("There is no such token")
        AgentTokens.new(actor).revoke(token)
        nothing
      end
    end

    struct RequestsEndpoint
      include Azu::Endpoint(NoInput, Azu::Response::Json(Items(AgentRequestView)))
      include Served

      def call : Azu::Response::Json(Items(AgentRequestView))
        json(Items.new(AgentRequestView.list(AgentRequests.list)))
      end
    end

    struct AllowEndpoint
      include Azu::Endpoint(DecisionRequest, Azu::Response::Empty)
      include Served

      def call : Azu::Response::Empty
        decide(true, decision_request.note)
        nothing
      end
    end

    struct DeclineEndpoint
      include Azu::Endpoint(DecisionRequest, Azu::Response::Empty)
      include Served

      def call : Azu::Response::Empty
        decide(false, decision_request.note)
        nothing
      end
    end
  end

  module Served
    private def decide(allow : Bool, note : String?) : Nil
      request = AgentRequests.find(params["id"]) || raise NotFound.new("There is no such request")
      principal = context.principal? || raise Forbidden.new("Sign in first")
      AgentRequests.new(actor).decide(request, principal, allow, note)
    end
  end
end
