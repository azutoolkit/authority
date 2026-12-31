module Authority::API
  # Looking at the dashboards of deployed applications: who asked, who may, and the answer.
  module Dashboards
    struct RequestsEndpoint
      include Azu::Endpoint(NoInput, Azu::Response::Json(Items(DashboardRequestView)))
      include Served

      # How many the console shows
      SHOWN = 100

      def call : Azu::Response::Json(Items(DashboardRequestView))
        user = current.user
        json(Items.new(DashboardRequestView.list(DashboardAccess.visible_to(user, SHOWN), user)))
      end
    end

    struct ApproveEndpoint
      include Azu::Endpoint(DashboardApprovalRequest, Azu::Response::Empty)
      include Served

      def call : Azu::Response::Empty
        form = dashboard_approval_request
        Reauthentication.check!(current, form.password)
        DashboardAccess.new(actor).approve(dashboard_request, form.note)
        nothing
      end
    end

    struct RefuseEndpoint
      include Azu::Endpoint(DashboardRefusalRequest, Azu::Response::Empty)
      include Served

      def call : Azu::Response::Empty
        DashboardAccess.new(actor).refuse(dashboard_request, dashboard_refusal_request.note)
        nothing
      end
    end

    struct RevokeEndpoint
      include Azu::Endpoint(NoInput, Azu::Response::Empty)
      include Served

      def call : Azu::Response::Empty
        DashboardAccess.new(actor).revoke(dashboard_request)
        nothing
      end
    end

    struct TargetsEndpoint
      include Azu::Endpoint(NoInput, Azu::Response::Json(Items(DashboardTargetView)))
      include Served

      def call : Azu::Response::Json(Items(DashboardTargetView))
        json(Items.new(DashboardTargetView.list(DashboardTarget.query.order_by(name: :asc).all)))
      end
    end

    struct CreateTargetEndpoint
      include Azu::Endpoint(DashboardTargetRequest, Azu::Response::Json(DashboardTargetView))
      include Served

      def call : Azu::Response::Json(DashboardTargetView)
        target = DashboardTargets.new(actor).create(dashboard_target_request.input)
        status 201
        json(DashboardTargetView.new(target, [] of DashboardMemberView))
      end
    end

    struct UpdateTargetEndpoint
      include Azu::Endpoint(DashboardTargetRequest, Azu::Response::Json(DashboardTargetView))
      include Served

      def call : Azu::Response::Json(DashboardTargetView)
        target = DashboardTargets.new(actor).update(dashboard_target, dashboard_target_request.input)
        json(DashboardTargetView.list([target]).first)
      end
    end

    struct DeleteTargetEndpoint
      include Azu::Endpoint(NoInput, Azu::Response::Empty)
      include Served

      def call : Azu::Response::Empty
        DashboardTargets.new(actor).delete(dashboard_target)
        nothing
      end
    end

    struct MemberEndpoint
      include Azu::Endpoint(DashboardMemberRequest, Azu::Response::Json(DashboardTargetView))
      include Served

      def call : Azu::Response::Json(DashboardTargetView)
        form = dashboard_member_request
        user = User.with_email(form.email) || raise Invalid.new("email", "is no account here")
        target = dashboard_target
        DashboardTargets.new(actor).allow(target, user, form.may_ask?, form.may_approve?)
        json(DashboardTargetView.list([target]).first)
      end
    end
  end

  module Served
    private def dashboard_request : DashboardRequest
      DashboardAccess.visible?(params["id"], current.user) || raise NotFound.new("There is no such request")
    end

    private def dashboard_target : DashboardTarget
      DashboardTarget.find_by(id: params["id"]) || raise NotFound.new("There is no such target")
    end
  end
end
