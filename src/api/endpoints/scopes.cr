module Authority::API
  # The scope the path names.
  module OneScope
    private def scope : Scope
      Scope.find_by(id: params["id"]) || raise NotFound.new("There is no such scope")
    end
  end

  module Scopes
    struct IndexEndpoint
      include Azu::Endpoint(NoInput, Azu::Response::Json(Items(ScopeView)))
      include Served
      mcp_tool "scopes_list", description: "List what applications may ask people for"

      def call : Azu::Response::Json(Items(ScopeView))
        standard = Authority::Scopes::STANDARD.map { |name, text| ScopeView.new(name, text) }
        json(Items.new(standard + Scope.query.order_by(name: :asc).all.map { |scope| ScopeView.new(scope) }))
      end
    end

    struct CreateEndpoint
      include Azu::Endpoint(ScopeCreateRequest, Azu::Response::Json(ScopeView))
      include Served

      def call : Azu::Response::Json(ScopeView)
        scope = Authority::Scopes.new(actor).create(scope_create_request.name, scope_create_request.description)
        status 201
        json(ScopeView.new(scope))
      end
    end

    struct UpdateEndpoint
      include Azu::Endpoint(ScopeUpdateRequest, Azu::Response::Json(ScopeView))
      include Served
      include OneScope

      def call : Azu::Response::Json(ScopeView)
        json(ScopeView.new(Authority::Scopes.new(actor).describe(scope, scope_update_request.description)))
      end
    end

    struct DeleteEndpoint
      include Azu::Endpoint(NoInput, Azu::Response::Empty)
      include Served
      include OneScope

      def call : Azu::Response::Empty
        Authority::Scopes.new(actor).delete(scope)
        nothing
      end
    end
  end
end
