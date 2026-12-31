import type { AgentRequest, AgentToken, AgentTokenInput, AuditEvent, AuditFilter, Client, ClientFilter, ClientInput, ClientSecret, Consent, DashboardRequest, DashboardTarget, DashboardTargetInput, Enrolment, GrantType, Identity, Me, Overview, Page, Paging, Provider, ProviderInput, Role, Scope, Session, Setting, SigningKey, User, UserFilter } from '~/types/api'

/** Everything the console needs from a backend. `liveDriver` speaks HTTP, `mockDriver` keeps made-up data in memory. */
export interface AuthorityApi {
  /** The caller's own account. Changes that protect it ask for its password again. */
  me: {
    show(): Promise<Me>
    rename(name: string): Promise<User>
    changeEmail(email: string, password: string): Promise<User>
    changePassword(password: string, current: string): Promise<void>
    sessions(): Promise<Session[]>
    endSession(id: string): Promise<void>
    endOtherSessions(): Promise<number>
    consents(): Promise<Consent[]>
    revokeConsent(id: string): Promise<void>
    identities(): Promise<Identity[]>
    disconnect(id: string, password: string): Promise<void>
    startTwoFactor(password: string): Promise<Enrolment>
    confirmTwoFactor(code: string): Promise<string[]>
    renewRecoveryCodes(password: string): Promise<string[]>
    disableTwoFactor(password: string): Promise<void>
  }
  overview(): Promise<Overview>
  users: {
    list(filter: UserFilter & Paging): Promise<Page<User>>
    show(id: string): Promise<User>
    invite(input: { email: string; name: string; role: Role }): Promise<User>
    update(id: string, input: { email?: string; name?: string }): Promise<User>
    setRole(id: string, role: Role): Promise<User>
    disable(id: string): Promise<User>
    enable(id: string): Promise<User>
    unlock(id: string): Promise<User>
    sendPasswordLink(id: string): Promise<void>
    removeTwoFactor(id: string): Promise<void>
    endSessions(id: string): Promise<number>
    identities(id: string): Promise<Identity[]>
    remove(id: string): Promise<void>
  }
  clients: {
    list(filter: ClientFilter & Paging): Promise<Page<Client>>
    show(id: string): Promise<Client>
    create(input: ClientInput): Promise<ClientSecret>
    update(id: string, input: ClientInput): Promise<Client>
    renewSecret(id: string, overlapHours: number): Promise<ClientSecret>
    disable(id: string): Promise<Client>
    enable(id: string): Promise<Client>
    remove(id: string): Promise<void>
    grantTypes(): Promise<GrantType[]>
  }
  scopes: {
    list(): Promise<Scope[]>
    create(input: { name: string; description: string }): Promise<Scope>
    describe(id: string, description: string): Promise<Scope>
    remove(id: string): Promise<void>
  }
  sessions: {
    list(filter: { user_id?: string } & Paging): Promise<Page<Session>>
    end(id: string): Promise<void>
  }
  consents: {
    list(filter: { user_id?: string; client_id?: string } & Paging): Promise<Page<Consent>>
    revoke(id: string): Promise<void>
  }
  agents: {
    tokens(filter: { user_id?: string } & Paging): Promise<Page<AgentToken>>
    /** Makes a token for an agent of the caller; its text is given this once. */
    createToken(input: AgentTokenInput): Promise<{ token: AgentToken; secret: string }>
    /** `own` for a token of the caller, which needs no administrator. */
    revokeToken(id: string, own: boolean): Promise<void>
    requests(): Promise<AgentRequest[]>
    decide(id: string, allow: boolean, note: string): Promise<void>
  }
  /** Looking at the dashboards of deployments. Whoever a target names decides, whatever their role. */
  dashboards: {
    requests(): Promise<DashboardRequest[]>
    approve(id: string, password: string, note: string): Promise<void>
    refuse(id: string, note: string): Promise<void>
    revoke(id: string): Promise<void>
    targets(): Promise<DashboardTarget[]>
    createTarget(input: DashboardTargetInput): Promise<DashboardTarget>
    updateTarget(id: string, input: DashboardTargetInput): Promise<DashboardTarget>
    removeTarget(id: string): Promise<void>
    /** Neither `may_ask` nor `may_approve` takes the person off the target. */
    setMember(id: string, member: { email: string; may_ask: boolean; may_approve: boolean }): Promise<DashboardTarget>
  }
  audit: {
    list(filter: AuditFilter & Paging): Promise<Page<AuditEvent>>
    /** Where a browser downloads the log; the filter applies, the page does not. */
    exportUrl(filter: AuditFilter, format: 'csv' | 'json'): string
  }
  settings: {
    list(): Promise<Setting[]>
    change(name: string, value: string): Promise<Setting>
    reset(name: string): Promise<Setting>
  }
  providers: {
    list(): Promise<Provider[]>
    save(name: string, input: ProviderInput): Promise<Provider>
    remove(name: string): Promise<void>
  }
  signingKeys: {
    list(): Promise<SigningKey[]>
    rotate(immediately: boolean): Promise<SigningKey[]>
  }
}
