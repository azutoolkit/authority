module Authority::API
  # What the endpoints of the API share.
  module Served
    private def actor : Actor
      agent.try(&.actor) || context.actor
    end

    # The agent that asks, when it is one.
    private def agent : AgentCaller?
      context.principal?.as?(AgentCaller)
    end

    # Who asks. The gate let nobody else in.
    private def current : Authority::Sessions::Current
      context.signed_in || raise SignInRefused.new("Sign in first")
    end

    private def account(id : String = params["id"]) : User
      User.find_by(id: id) || raise NotFound.new("There is no such account")
    end

    # The account the path names, which is not the caller's. What protects your own account is changed below `/me`,
    # where the password is asked: a browser left open is not enough.
    private def someone_else : User
      account.tap { |user| raise Forbidden.new("Change your own account on your own page") if user.id == actor.id }
    end

    private def role(name : String) : Role
      Role.from_name?(name) || raise Invalid.new("role", "must be one of #{Role.values.map(&.name).join(", ")}")
    end

    # One page of *query*, newest first, each row made into what is shown by the block, which gets the whole page.
    private def page_of(query, request : Paged, &)
      limit = request.limit.clamp(1, Paged::MAX)
      request.cursor.presence.try { |last| query = query.where { id < last } }
      rows = query.order_by(id: :desc).limit(limit + 1).all
      more = rows.size > limit
      rows = rows.first(limit)
      items = yield rows
      Page.new(items, more ? rows.last.id : nil)
    end

    private def json(value : T) : Azu::Response::Json(T) forall T
      Azu::Response::Json.new(value)
    end

    private def nothing : Azu::Response::Empty
      status 204
      Azu::Response::Empty.new
    end
  end
end
