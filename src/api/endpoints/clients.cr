module Authority::API
  # The application the path names.
  module OneClient
    private def client : Client
      Client.find_by(id: params["id"]) || raise NotFound.new("There is no such application")
    end
  end

  module Clients
    struct IndexEndpoint
      include Azu::Endpoint(ClientListRequest, Azu::Response::Json(Page(ClientView)))
      include Served
      mcp_tool "applications_list", description: "List the applications, newest first"

      def call : Azu::Response::Json(Page(ClientView))
        json(page_of(found, client_list_request) { |clients| clients.map { |client| ClientView.new(client) } })
      end

      private def found
        query = Client.query
        client_list_request.q.presence.try do |text|
          pattern = SearchText.pattern(text)
          query = query.where { name.ilike(pattern) | (id == text) }
        end
        case client_list_request.status.presence
        when nil        then query
        when "enabled"  then query.where(disabled_at: nil)
        when "disabled" then query.where.not(disabled_at: nil)
        else                 raise Invalid.new("status", "must be enabled or disabled")
        end
      end
    end

    struct CreateEndpoint
      include Azu::Endpoint(ClientRequest, Azu::Response::Json(ClientSecretView))
      include Served

      def call : Azu::Response::Json(ClientSecretView)
        client, secret = Authority::Clients.new(actor).create(client_request.input)
        status 201
        json(ClientSecretView.new(client, secret))
      end
    end

    struct ShowEndpoint
      include Azu::Endpoint(NoInput, Azu::Response::Json(ClientView))
      include Served
      include OneClient
      mcp_tool "applications_show", description: "Show an application"

      def call : Azu::Response::Json(ClientView)
        json(ClientView.new(client))
      end
    end

    struct UpdateEndpoint
      include Azu::Endpoint(ClientRequest, Azu::Response::Json(ClientView))
      include Served
      include OneClient

      def call : Azu::Response::Json(ClientView)
        json(ClientView.new(Authority::Clients.new(actor).update(client, client_request.input)))
      end
    end

    struct SecretEndpoint
      include Azu::Endpoint(SecretRequest, Azu::Response::Json(ClientSecretView))
      include Served
      include OneClient

      def call : Azu::Response::Json(ClientSecretView)
        application = client
        secret = Authority::Clients.new(actor).rotate_secret(application, secret_request.overlap_hours.hours)
        json(ClientSecretView.new(application, secret))
      end
    end

    struct DisableEndpoint
      include Azu::Endpoint(NoInput, Azu::Response::Json(ClientView))
      include Served
      include OneClient
      mcp_tool "applications_disable", description: "Disable an application: nobody signs in to it, and its tokens stop working", confirm: true, task: true

      def call : Azu::Response::Json(ClientView)
        json(ClientView.new(Authority::Clients.new(actor).disable(client)))
      end
    end

    struct EnableEndpoint
      include Azu::Endpoint(NoInput, Azu::Response::Json(ClientView))
      include Served
      include OneClient

      def call : Azu::Response::Json(ClientView)
        json(ClientView.new(Authority::Clients.new(actor).enable(client)))
      end
    end

    struct DeleteEndpoint
      include Azu::Endpoint(NoInput, Azu::Response::Empty)
      include Served
      include OneClient

      def call : Azu::Response::Empty
        Authority::Clients.new(actor).delete(client)
        nothing
      end
    end

    struct GrantTypesEndpoint
      include Azu::Endpoint(NoInput, Azu::Response::Json(Items(GrantTypeView)))
      include Served

      def call : Azu::Response::Json(Items(GrantTypeView))
        json(Items.new(Authority::Clients::GRANT_TYPES.map { |name, text| GrantTypeView.new(name, text) }))
      end
    end
  end
end
