module Authority::API
  module Me
    struct ShowEndpoint
      include Azu::Endpoint(NoInput, Azu::Response::Json(MeView))
      include Served

      def call : Azu::Response::Json(MeView)
        json(MeView.new(current, actor))
      end
    end

    struct UpdateEndpoint
      include Azu::Endpoint(ProfileRequest, Azu::Response::Json(UserView))
      include Served

      def call : Azu::Response::Json(UserView)
        json(UserView.of(Accounts.new(actor).update(current.user, profile_request.name, current.user.email)))
      end
    end

    struct EmailEndpoint
      include Azu::Endpoint(EmailChangeRequest, Azu::Response::Json(UserView))
      include Served

      def call : Azu::Response::Json(UserView)
        Reauthentication.check!(current, email_change_request.password)
        json(UserView.of(Accounts.new(actor).update(current.user, current.user.name, email_change_request.email)))
      end
    end

    struct PasswordEndpoint
      include Azu::Endpoint(PasswordChangeRequest, Azu::Response::Empty)
      include Served

      def call : Azu::Response::Empty
        Reauthentication.check!(current, password_change_request.current_password)
        Accounts.new(actor).set_password(current.user, password_change_request.password, keep: current.session)
        nothing
      end
    end

    struct SessionsEndpoint
      include Azu::Endpoint(NoInput, Azu::Response::Json(Items(SessionView)))
      include Served

      def call : Azu::Response::Json(Items(SessionView))
        sessions = Authority::Sessions.live.where(user_id: current.user.id!).order_by(last_seen_at: :desc).all
        json(Items.new(SessionView.list(sessions, current.session)))
      end
    end

    struct EndSessionEndpoint
      include Azu::Endpoint(NoInput, Azu::Response::Empty)
      include Served

      def call : Azu::Response::Empty
        session = UserSession.find_by(id: params["id"], user_id: current.user.id!) || raise NotFound.new("There is no such session")
        Accounts.new(actor).end_session(current.user, session)
        nothing
      end
    end

    struct EndOtherSessionsEndpoint
      include Azu::Endpoint(NoInput, Azu::Response::Json(EndedView))
      include Served

      def call : Azu::Response::Json(EndedView)
        json(EndedView.new(Accounts.new(actor).end_sessions(current.user, except: current.session)))
      end
    end

    struct ConsentsEndpoint
      include Azu::Endpoint(NoInput, Azu::Response::Json(Items(ConsentView)))
      include Served

      def call : Azu::Response::Json(Items(ConsentView))
        json(Items.new(ConsentView.list(Authority::Consents.of(current.user))))
      end
    end

    struct RevokeConsentEndpoint
      include Azu::Endpoint(NoInput, Azu::Response::Empty)
      include Served

      def call : Azu::Response::Empty
        consent = Consent.find_by(id: params["id"], user_id: current.user.id!) || raise NotFound.new("You allowed no such application")
        Authority::Consents.revoke(consent, actor)
        nothing
      end
    end

    struct IdentitiesEndpoint
      include Azu::Endpoint(NoInput, Azu::Response::Json(Items(IdentityView)))
      include Served

      def call : Azu::Response::Json(Items(IdentityView))
        identities = Identity.where(user_id: current.user.id!).order_by(provider: :asc).all
        json(Items.new(identities.map { |identity| IdentityView.new(identity) }))
      end
    end

    struct DisconnectEndpoint
      include Azu::Endpoint(ProofRequest, Azu::Response::Empty)
      include Served

      def call : Azu::Response::Empty
        identity = Identity.find_by(id: params["id"], user_id: current.user.id!) || raise NotFound.new("There is no such sign-in")
        Reauthentication.check!(current, proof_request.password)
        Accounts.new(actor).disconnect(current.user, identity)
        nothing
      end
    end
  end
end
