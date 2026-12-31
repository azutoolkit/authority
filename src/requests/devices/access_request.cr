module Authority
  # Why a person wants to look at the dashboard of a deployment.
  struct Devices::AccessRequest
    include Azu::Request

    getter user_code : String = ""
    # "ask", or "continue" with what they have open already
    getter decision : String = ""
    getter reason : String = ""
    getter ticket : String = ""
    getter minutes : Int32 = DashboardAccess::DEFAULT
  end
end
