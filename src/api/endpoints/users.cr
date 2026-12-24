module Authority::API
  module Users
    struct IndexEndpoint
      include Azu::Endpoint(UserListRequest, Azu::Response::Json(Page(UserView)))
      include Served
      mcp_tool "users_list", description: "List the accounts, newest first"

      def call : Azu::Response::Json(Page(UserView))
        json(page_of(found, user_list_request) { |users| UserView.list(users) })
      end

      private def found
        query = User.query
        user_list_request.q.presence.try do |text|
          pattern = SearchText.pattern(text)
          query = query.where { email.ilike(pattern) | name.ilike(pattern) }
        end
        user_list_request.role.presence.try { |name| query = query.where(role: role(name).name) }
        now = Azu::Clock.now
        case user_list_request.status.presence
        when nil          then query
        when "active"     then query.where(disabled_at: nil).where { locked_until.null | (locked_until <= now) }
        when "locked"     then query.where(disabled_at: nil).where { locked_until > now }
        when "disabled"   then query.where.not(disabled_at: nil)
        when "unverified" then query.where(email_verified_at: nil)
        else                   raise Invalid.new("status", "must be active, locked, disabled or unverified")
        end
      end
    end

    struct CreateEndpoint
      include Azu::Endpoint(UserCreateRequest, Azu::Response::Json(UserView))
      include Served
      mcp_tool "users_invite", description: "Make an account with the role user and mail its owner an invitation",
        confirm: true, task: true

      def call : Azu::Response::Json(UserView)
        form = user_create_request
        raise Forbidden.new("An agent invites people with the role user; a person gives them another") if agent && form.role != "user"
        user = Accounts.new(actor).invite(form.email, form.name, role(form.role))
        status 201
        json(UserView.of(user))
      end
    end

    struct ShowEndpoint
      include Azu::Endpoint(NoInput, Azu::Response::Json(UserView))
      include Served
      mcp_tool "users_show", description: "Show an account"

      def call : Azu::Response::Json(UserView)
        json(UserView.of(account))
      end
    end

    struct UpdateEndpoint
      include Azu::Endpoint(UserUpdateRequest, Azu::Response::Json(UserView))
      include Served

      def call : Azu::Response::Json(UserView)
        user, form = someone_else, user_update_request
        json(UserView.of(Accounts.new(actor).update(user, form.name || user.name, form.email || user.email)))
      end
    end

    struct DeleteEndpoint
      include Azu::Endpoint(NoInput, Azu::Response::Empty)
      include Served

      def call : Azu::Response::Empty
        Accounts.new(actor).delete(account)
        nothing
      end
    end

    struct RoleEndpoint
      include Azu::Endpoint(RoleRequest, Azu::Response::Json(UserView))
      include Served

      def call : Azu::Response::Json(UserView)
        json(UserView.of(Accounts.new(actor).change_role(account, role(role_request.role))))
      end
    end

    struct DisableEndpoint
      include Azu::Endpoint(NoInput, Azu::Response::Json(UserView))
      include Served

      def call : Azu::Response::Json(UserView)
        json(UserView.of(Accounts.new(actor).disable(account)))
      end
    end

    struct EnableEndpoint
      include Azu::Endpoint(NoInput, Azu::Response::Json(UserView))
      include Served

      def call : Azu::Response::Json(UserView)
        json(UserView.of(Accounts.new(actor).enable(account)))
      end
    end

    struct UnlockEndpoint
      include Azu::Endpoint(NoInput, Azu::Response::Json(UserView))
      include Served
      mcp_tool "users_unlock", description: "Unlock an account that is locked after wrong passwords", confirm: true, task: true

      def call : Azu::Response::Json(UserView)
        json(UserView.of(Accounts.new(actor).unlock(account)))
      end
    end

    struct PasswordLinkEndpoint
      include Azu::Endpoint(NoInput, Azu::Response::Empty)
      include Served

      def call : Azu::Response::Empty
        Accounts.new(actor).send_password_link(someone_else)
        nothing
      end
    end

    # For someone who lost their authenticator app and their recovery codes.
    struct RemoveTwoFactorEndpoint
      include Azu::Endpoint(NoInput, Azu::Response::Empty)
      include Served

      def call : Azu::Response::Empty
        Authority::TwoFactor.new(someone_else, actor).disable
        nothing
      end
    end

    struct EndSessionsEndpoint
      include Azu::Endpoint(NoInput, Azu::Response::Json(EndedView))
      include Served
      mcp_tool "users_end_sessions", description: "Sign an account out everywhere", confirm: true, task: true

      def call : Azu::Response::Json(EndedView)
        json(EndedView.new(Accounts.new(actor).end_sessions(account)))
      end
    end

    struct IdentitiesEndpoint
      include Azu::Endpoint(NoInput, Azu::Response::Json(Items(IdentityView)))
      include Served
      mcp_tool "users_identities", description: "List the other providers an account signs in with"

      def call : Azu::Response::Json(Items(IdentityView))
        identities = Identity.where(user_id: account.id!).order_by(provider: :asc).all
        json(Items.new(identities.map { |identity| IdentityView.new(identity) }))
      end
    end
  end
end
