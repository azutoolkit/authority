module Authority::API
  # Every route and what it needs. A `get` needs at least a viewer and a change an administrator, unless the line says
  # otherwise; what an administrator may do to whom is the services' to decide. `enrolment_exempt` routes answer someone
  # who still has to set up a second factor. The routes with `delegation` are the tools of agents (`mcp_tool`); an agent
  # is refused everywhere else.
  AGENTS = [] of String # an agent of a person; its scopes became the role it calls with

  private def self.draw(app : Azu::App) : Nil
    app.config.install_preset_hooks!
    app.router.around_dispatch(Answers.new)
    app.routes do
      get "/me", Me::ShowEndpoint, role: :user, enrolment_exempt: true, summary: "Who is signed in"
      patch "/me", Me::UpdateEndpoint, role: :user, summary: "Change your name"
      put "/me/email", Me::EmailEndpoint, role: :user, summary: "Change your address"
      put "/me/password", Me::PasswordEndpoint, role: :user, enrolment_exempt: true, success_status: 204, summary: "Change your password"
      get "/me/sessions", Me::SessionsEndpoint, role: :user, summary: "List where you are signed in"
      delete "/me/sessions", Me::EndOtherSessionsEndpoint, role: :user, summary: "Sign out everywhere else"
      delete "/me/sessions/:id", Me::EndSessionEndpoint, role: :user, success_status: 204, summary: "Sign out somewhere"
      get "/me/consents", Me::ConsentsEndpoint, role: :user, summary: "List the applications you allowed"
      delete "/me/consents/:id", Me::RevokeConsentEndpoint, role: :user, success_status: 204, summary: "Take a permission back"
      get "/me/identities", Me::IdentitiesEndpoint, role: :user, summary: "List the other providers you sign in with"
      post "/me/identities/:id/disconnect", Me::DisconnectEndpoint, role: :user, success_status: 204, summary: "Stop signing in with another provider"

      post "/me/two-factor", TwoFactor::StartEndpoint, role: :user, enrolment_exempt: true, success_status: 201, summary: "Get a secret for an authenticator app"
      post "/me/two-factor/confirm", TwoFactor::ConfirmEndpoint, role: :user, enrolment_exempt: true, summary: "Turn two-factor authentication on"
      post "/me/two-factor/recovery-codes", TwoFactor::RecoveryCodesEndpoint, role: :user, summary: "Make new recovery codes"
      post "/me/two-factor/disable", TwoFactor::DisableEndpoint, role: :user, success_status: 204, summary: "Turn two-factor authentication off"

      get "/overview", Server::OverviewEndpoint, role: :viewer, delegation: AGENTS, summary: "Count accounts, applications and sign-ins"
      get "/openapi.json", Server::DocumentEndpoint, summary: "Describe this API"

      get "/users", Users::IndexEndpoint, role: :viewer, delegation: AGENTS, summary: "List the accounts"
      post "/users", Users::CreateEndpoint, role: :admin, delegation: AGENTS, success_status: 201, summary: "Make an account and mail an invitation"
      get "/users/:id", Users::ShowEndpoint, role: :viewer, delegation: AGENTS, summary: "Show an account"
      patch "/users/:id", Users::UpdateEndpoint, summary: "Change the name or address of an account"
      delete "/users/:id", Users::DeleteEndpoint, success_status: 204, summary: "Delete an account"
      put "/users/:id/role", Users::RoleEndpoint, summary: "Give an account another role"
      post "/users/:id/disable", Users::DisableEndpoint, summary: "Disable an account and end its sessions"
      post "/users/:id/enable", Users::EnableEndpoint, summary: "Enable an account"
      post "/users/:id/unlock", Users::UnlockEndpoint, role: :admin, delegation: AGENTS, summary: "Unlock an account"
      post "/users/:id/password-link", Users::PasswordLinkEndpoint, success_status: 204, summary: "Mail a link to set a new password"
      delete "/users/:id/two-factor", Users::RemoveTwoFactorEndpoint, success_status: 204, summary: "Turn off the second factor of an account"
      delete "/users/:id/sessions", Users::EndSessionsEndpoint, role: :admin, delegation: AGENTS, summary: "End the sessions of an account"
      get "/users/:id/identities", Users::IdentitiesEndpoint, role: :viewer, delegation: AGENTS, summary: "List the other providers an account signs in with"

      get "/clients", Clients::IndexEndpoint, role: :viewer, delegation: AGENTS, summary: "List the applications"
      post "/clients", Clients::CreateEndpoint, success_status: 201, summary: "Register an application"
      get "/clients/:id", Clients::ShowEndpoint, role: :viewer, delegation: AGENTS, summary: "Show an application"
      put "/clients/:id", Clients::UpdateEndpoint, summary: "Change an application"
      delete "/clients/:id", Clients::DeleteEndpoint, success_status: 204, summary: "Delete an application"
      post "/clients/:id/secret", Clients::SecretEndpoint, summary: "Give an application a new secret"
      post "/clients/:id/disable", Clients::DisableEndpoint, role: :admin, delegation: AGENTS, summary: "Disable an application"
      post "/clients/:id/enable", Clients::EnableEndpoint, summary: "Enable an application"
      get "/grant-types", Clients::GrantTypesEndpoint, summary: "List what an application may be registered for"

      get "/scopes", Scopes::IndexEndpoint, role: :viewer, delegation: AGENTS, summary: "List the scopes"
      post "/scopes", Scopes::CreateEndpoint, success_status: 201, summary: "Add a scope"
      patch "/scopes/:id", Scopes::UpdateEndpoint, summary: "Change the description of a scope"
      delete "/scopes/:id", Scopes::DeleteEndpoint, success_status: 204, summary: "Delete a scope"

      get "/sessions", Sessions::IndexEndpoint, role: :viewer, delegation: AGENTS, summary: "List who is signed in"
      delete "/sessions/:id", Sessions::DeleteEndpoint, success_status: 204, summary: "End a session"
      get "/consents", Consents::IndexEndpoint, role: :viewer, delegation: AGENTS, summary: "List what people allowed applications"
      delete "/consents/:id", Consents::DeleteEndpoint, success_status: 204, summary: "Take a permission back for someone"

      get "/audit-events", AuditEvents::IndexEndpoint, role: :viewer, delegation: AGENTS, summary: "Read the audit log"
      get "/audit-events/export", AuditEvents::ExportEndpoint, role: :admin, summary: "Download the audit log"

      post "/me/agent-tokens", Agents::CreateTokenEndpoint, role: :viewer, success_status: 201, summary: "Make a token for an agent of yours"
      delete "/me/agent-tokens/:id", Agents::RevokeOwnTokenEndpoint, role: :viewer, success_status: 204, summary: "Revoke a token of yours"
      get "/agent-tokens", Agents::TokensEndpoint, summary: "List the tokens of everyone's agents"
      delete "/agent-tokens/:id", Agents::RevokeTokenEndpoint, success_status: 204, summary: "Revoke the token of someone's agent"
      get "/agent-requests", Agents::RequestsEndpoint, summary: "List the changes agents asked for"
      post "/agent-requests/:id/allow", Agents::AllowEndpoint, success_status: 204, summary: "Allow a change an agent asked for"
      post "/agent-requests/:id/decline", Agents::DeclineEndpoint, success_status: 204, summary: "Decline a change an agent asked for"

      get "/dashboard-requests", Dashboards::RequestsEndpoint, role: :user, summary: "List who asked to look at the dashboard of a deployment"
      post "/dashboard-requests/:id/approve", Dashboards::ApproveEndpoint, role: :user, success_status: 204, summary: "Let someone look at a dashboard"
      post "/dashboard-requests/:id/refuse", Dashboards::RefuseEndpoint, role: :user, success_status: 204, summary: "Refuse to let someone look at a dashboard"
      post "/dashboard-requests/:id/revoke", Dashboards::RevokeEndpoint, role: :user, success_status: 204, summary: "End someone's look at a dashboard"
      get "/dashboard-targets", Dashboards::TargetsEndpoint, role: :viewer, summary: "List the deployments whose dashboard may be looked at"
      post "/dashboard-targets", Dashboards::CreateTargetEndpoint, role: :super_admin, success_status: 201, summary: "Add a deployment"
      put "/dashboard-targets/:id", Dashboards::UpdateTargetEndpoint, role: :super_admin, summary: "Change a deployment"
      delete "/dashboard-targets/:id", Dashboards::DeleteTargetEndpoint, role: :super_admin, success_status: 204, summary: "Delete a deployment"
      put "/dashboard-targets/:id/members", Dashboards::MemberEndpoint, role: :super_admin, summary: "Say who may ask and who approves"

      get "/settings", Server::SettingsEndpoint, summary: "List the settings"
      put "/settings/:name", Server::ChangeSettingEndpoint, summary: "Change a setting"
      delete "/settings/:name", Server::ResetSettingEndpoint, summary: "Put a setting back to its default"
      get "/identity-providers", Server::ProvidersEndpoint, summary: "List the providers people may sign in with"
      put "/identity-providers/:name", Server::SaveProviderEndpoint, summary: "Set a provider up"
      delete "/identity-providers/:name", Server::DeleteProviderEndpoint, success_status: 204, summary: "Remove a provider"
      get "/signing-keys", Server::SigningKeysEndpoint, summary: "List the keys that sign tokens"
      post "/signing-keys", Server::RotateSigningKeysEndpoint, role: :super_admin, success_status: 201, summary: "Make a new signing key"
    end
  end
end
