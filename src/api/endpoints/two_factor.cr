module Authority::API
  module TwoFactor
    struct StartEndpoint
      include Azu::Endpoint(ProofRequest, Azu::Response::Json(EnrolmentView))
      include Served

      def call : Azu::Response::Json(EnrolmentView)
        Reauthentication.check!(current, proof_request.password)
        status 201
        json(EnrolmentView.new(Authority::TwoFactor.new(current.user, actor).start))
      end
    end

    # The account's other sessions end: they began without the second factor.
    struct ConfirmEndpoint
      include Azu::Endpoint(CodeRequest, Azu::Response::Json(RecoveryCodesView))
      include Served

      def call : Azu::Response::Json(RecoveryCodesView)
        codes = Authority::TwoFactor.new(current.user, actor).confirm(code_request.code)
        Accounts.new(actor).end_sessions(current.user, except: current.session)
        json(RecoveryCodesView.new(codes))
      end
    end

    struct RecoveryCodesEndpoint
      include Azu::Endpoint(ProofRequest, Azu::Response::Json(RecoveryCodesView))
      include Served

      def call : Azu::Response::Json(RecoveryCodesView)
        Reauthentication.check!(current, proof_request.password)
        json(RecoveryCodesView.new(Authority::TwoFactor.new(current.user, actor).renew_recovery_codes))
      end
    end

    struct DisableEndpoint
      include Azu::Endpoint(ProofRequest, Azu::Response::Empty)
      include Served

      def call : Azu::Response::Empty
        Reauthentication.check!(current, proof_request.password)
        Authority::TwoFactor.new(current.user, actor).disable
        nothing
      end
    end
  end
end
