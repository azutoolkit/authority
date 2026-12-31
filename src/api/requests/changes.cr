module Authority::API
  # The rules about the values are the services': these say what a request holds.

  struct ProfileRequest
    include Azu::Request

    getter name : String
  end

  struct EmailChangeRequest
    include Azu::Request

    getter email : String
    getter password : String = ""
  end

  struct PasswordChangeRequest
    include Azu::Request

    @[Azu::Doc("The password now; leave it out when the account has none")]
    getter current_password : String = ""
    getter password : String
  end

  # A change that asks again who someone is.
  struct ProofRequest
    include Azu::Request

    @[Azu::Doc("The password of the account; leave it out when it has none")]
    getter password : String = ""
  end

  struct CodeRequest
    include Azu::Request

    @[Azu::Doc("The code the authenticator app shows")]
    getter code : String
  end

  struct UserCreateRequest
    include Azu::Request

    getter email : String
    getter name : String
    @[Azu::Doc("user, viewer, admin or super_admin")]
    getter role : String = "user"
  end

  struct UserUpdateRequest
    include Azu::Request

    getter email : String?
    getter name : String?
  end

  struct RoleRequest
    include Azu::Request

    @[Azu::Doc("user, viewer, admin or super_admin")]
    getter role : String
  end

  struct ClientRequest
    include Azu::Request

    getter name : String
    getter? confidential : Bool
    getter redirect_uris : Array(String) = [] of String
    getter post_logout_redirect_uris : Array(String) = [] of String
    getter grant_types : Array(String) = ["authorization_code", "refresh_token"]
    getter scopes : Array(String) = ["openid", "profile", "email"]
    getter description : String?
    getter homepage_uri : String?
    getter logo_uri : String?

    def input : Authority::Clients::Input
      Authority::Clients::Input.new(name, confidential?, redirect_uris, post_logout_redirect_uris, grant_types, scopes,
        description, homepage_uri, logo_uri)
    end
  end

  struct SecretRequest
    include Azu::Request

    @[Azu::Doc("How long the secret of now keeps working, 0 to 168")]
    getter overlap_hours : Int32 = 0
    validate overlap_hours, in: 0..168, message: "must be between 0 and 168"
  end

  struct ScopeCreateRequest
    include Azu::Request

    getter name : String
    @[Azu::Doc("What people read when an application asks for it")]
    getter description : String
  end

  struct ScopeUpdateRequest
    include Azu::Request

    getter description : String
  end

  struct SettingRequest
    include Azu::Request

    getter value : String
  end

  struct ProviderRequest
    include Azu::Request

    getter client_id : String
    @[Azu::Doc("Leave it out to keep the one that is set")]
    getter secret : String?
    @[Azu::Doc("Microsoft only")]
    getter tenant : String?
    getter? enabled : Bool = true
  end

  struct AgentTokenRequest
    include Azu::Request

    getter name : String
    @[Azu::Doc("read, or write: also ask for changes, which wait for a person")]
    getter access : String = "read"
    @[Azu::Doc("How many days it works, 1 to 365")]
    getter days : Int32 = 30
    @[Azu::Doc("The password of the account; leave it out when it has none")]
    getter password : String = ""
  end

  struct DecisionRequest
    include Azu::Request

    @[Azu::Doc("What to tell the agent")]
    getter note : String = ""
    validate note, size: 0..200
  end

  struct DashboardTargetRequest
    include Azu::Request

    @[Azu::Doc("What people call it: small letters, digits and -")]
    getter name : String
    @[Azu::Doc("The address the application calls itself by: its REMOTE_DASHBOARD_URL")]
    getter resource : String
    @[Azu::Doc("The longest one approval lasts, 15 to 240")]
    getter max_minutes : Int32 = 240
    getter? enabled : Bool = true

    def input : Authority::DashboardTargets::Input
      Authority::DashboardTargets::Input.new(name, resource, max_minutes, enabled?)
    end
  end

  struct DashboardMemberRequest
    include Azu::Request

    getter email : String
    getter? may_ask : Bool = false
    @[Azu::Doc("Neither takes the person off the target")]
    getter? may_approve : Bool = false
  end

  struct DashboardApprovalRequest
    include Azu::Request

    @[Azu::Doc("The password of the account; leave it out when it has none")]
    getter password : String = ""
    @[Azu::Doc("Kept with the approval")]
    getter note : String = ""
  end

  struct DashboardRefusalRequest
    include Azu::Request

    @[Azu::Doc("What to tell the person")]
    getter note : String = ""
  end

  struct KeyRotationRequest
    include Azu::Request

    @[Azu::Doc("For a key that leaked: the new one signs at once and every token signed before stops working")]
    getter? immediately : Bool = false
  end
end
