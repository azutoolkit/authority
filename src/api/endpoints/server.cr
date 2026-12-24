module Authority::API
  module Server
    struct OverviewEndpoint
      include Azu::Endpoint(NoInput, Azu::Response::Json(OverviewView))
      include Served
      mcp_tool "overview_show", description: "Count accounts, applications, sessions and the sign-ins of two weeks"

      def call : Azu::Response::Json(OverviewView)
        json(OverviewView.new(Figures.new))
      end
    end

    # The OpenAPI document, which is JSON already.
    struct DocumentResponse
      include Azu::Response

      def render : String
        API.document
      end

      def write_to(context : HTTP::Server::Context) : Nil
        context.response.content_type = "application/json"
        context.response << render
      end
    end

    struct DocumentEndpoint
      include Azu::Endpoint(NoInput, DocumentResponse)

      def call : DocumentResponse
        DocumentResponse.new
      end
    end

    struct SettingsEndpoint
      include Azu::Endpoint(NoInput, Azu::Response::Json(Items(SettingView)))
      include Served

      def call : Azu::Response::Json(Items(SettingView))
        json(Items.new(Authority::Settings::CATALOG.map { |entry| SettingView.new(entry) }))
      end
    end

    struct ChangeSettingEndpoint
      include Azu::Endpoint(SettingRequest, Azu::Response::Json(SettingView))
      include Served

      def call : Azu::Response::Json(SettingView)
        Authority::Settings.change(params["name"], setting_request.value, actor)
        json(SettingView.new(Authority::Settings.definition(params["name"])))
      end
    end

    struct ResetSettingEndpoint
      include Azu::Endpoint(NoInput, Azu::Response::Json(SettingView))
      include Served

      def call : Azu::Response::Json(SettingView)
        Authority::Settings.reset(params["name"], actor)
        json(SettingView.new(Authority::Settings.definition(params["name"])))
      end
    end

    struct ProvidersEndpoint
      include Azu::Endpoint(NoInput, Azu::Response::Json(Items(ProviderView)))
      include Served

      def call : Azu::Response::Json(Items(ProviderView))
        rows = IdentityProvider.query.all.index_by(&.name)
        json(Items.new(SocialProviders::NAMES.keys.map { |name| ProviderView.new(name, rows[name]?) }))
      end
    end

    struct SaveProviderEndpoint
      include Azu::Endpoint(ProviderRequest, Azu::Response::Json(ProviderView))
      include Served

      def call : Azu::Response::Json(ProviderView)
        form = provider_request
        row = ProviderSetup.new(actor).save(params["name"], ProviderSetup::Input.new(form.client_id, form.secret, form.tenant, form.enabled?))
        json(ProviderView.new(row.name, row))
      end
    end

    struct DeleteProviderEndpoint
      include Azu::Endpoint(NoInput, Azu::Response::Empty)
      include Served

      def call : Azu::Response::Empty
        ProviderSetup.new(actor).delete(params["name"])
        nothing
      end
    end

    struct SigningKeysEndpoint
      include Azu::Endpoint(NoInput, Azu::Response::Json(Items(SigningKeyView)))
      include Served

      def call : Azu::Response::Json(Items(SigningKeyView))
        json(Items.new(SigningKeyView.list))
      end
    end

    struct RotateSigningKeysEndpoint
      include Azu::Endpoint(KeyRotationRequest, Azu::Response::Json(Items(SigningKeyView)))
      include Served

      def call : Azu::Response::Json(Items(SigningKeyView))
        Authority::SigningKeys.rotate(actor, now: key_rotation_request.immediately?)
        status 201
        json(Items.new(SigningKeyView.list))
      end
    end
  end
end
