export interface ApiErrorBody {
  error: { code: string; message: string; details?: unknown; request_id?: string }
}

/** Raised by every driver; `code` is stable, `message` is for people. */
export class ApiError extends Error {
  constructor(
    public readonly code: string,
    message: string,
    public readonly status = 0,
    public readonly details?: unknown,
  ) {
    super(message)
    this.name = 'ApiError'
  }

  get unauthenticated(): boolean {
    return this.status === 401
  }

  get twoFactorRequired(): boolean {
    return this.code === 'two_factor_required'
  }

  /** What is wrong with each field, first reason only. Empty when the refusal is not about a field. */
  get fields(): Record<string, string> {
    if (this.status !== 422 || typeof this.details !== 'object' || this.details === null || Array.isArray(this.details)) return {}
    return Object.fromEntries(
      Object.entries(this.details).flatMap(([field, reasons]) => {
        const first: unknown = Array.isArray(reasons) ? reasons[0] : reasons
        return typeof first === 'string' ? [[field, first]] : []
      }),
    )
  }
}

export interface Page<T> {
  items: T[]
  next_cursor: string | null
}

export type Role = 'user' | 'viewer' | 'admin' | 'super_admin'
export const ROLES: readonly Role[] = ['user', 'viewer', 'admin', 'super_admin']

export interface Reference {
  id: string
  name: string
}

export interface User {
  id: string
  email: string
  name: string
  role: Role
  status: 'active' | 'locked' | 'disabled'
  email_verified: boolean
  has_password: boolean
  two_factor: boolean
  locked_until: string | null
  disabled_at: string | null
  last_signed_in_at: string | null
  created_at: string | null
}

export interface Session {
  id: string
  user: Reference
  methods: string[]
  ip: string | null
  user_agent: string | null
  current: boolean
  authenticated_at: string
  last_seen_at: string
  expires_at: string
}

export interface Consent {
  id: string
  user: Reference
  client: Reference
  scopes: string[]
  granted_at: string
}

export interface Identity {
  id: string
  provider: string
  label: string
  email: string | null
  last_used_at: string | null
  created_at: string | null
}

export interface Me {
  user: User
  session: Session
  two_factor_required: boolean
  recovery_codes_left: number
  password_needed: boolean
  server: { issuer: string; version: string }
}

export interface Enrolment {
  secret: string
  uri: string
}

export interface ClientInput {
  name: string
  confidential: boolean
  redirect_uris: string[]
  post_logout_redirect_uris: string[]
  grant_types: string[]
  scopes: string[]
  description: string | null
  homepage_uri: string | null
  logo_uri: string | null
}

export interface Client extends ClientInput {
  id: string
  enabled: boolean
  secret_changed_at: string | null
  previous_secret_expires_at: string | null
  created_at: string | null
  updated_at: string | null
}

/** An application and its secret, which is shown this once. */
export interface ClientSecret {
  client: Client
  secret: string | null
}

export interface GrantType {
  name: string
  description: string
  needs_secret: boolean
}

export interface Scope {
  id: string | null
  name: string
  description: string
  standard: boolean
}

export interface AuditEvent {
  id: string
  action: string
  outcome: 'ok' | 'refused' | 'failed' | 'pending'
  actor_type: string
  actor_id: string | null
  actor_name: string | null
  /** The agent that did it for the actor. */
  agent_id: string | null
  agent_name: string | null
  target_type: string | null
  target_id: string | null
  target_name: string | null
  detail: unknown
  ip: string | null
  request_id: string | null
  created_at: string | null
}

export interface Setting {
  name: string
  kind: 'number' | 'flag'
  group: string
  label: string
  help: string
  value: string
  default: string
  minimum: number | null
  maximum: number | null
  locked: boolean
  variable: string
}

export interface Provider {
  name: string
  label: string
  configured: boolean
  enabled: boolean
  client_id: string | null
  tenant: string | null
  callback: string
  updated_at: string | null
}

export interface ProviderInput {
  client_id: string
  secret?: string
  tenant?: string
  enabled: boolean
}

export interface SigningKey {
  id: string
  signing: boolean
  signs_from: string
}

export interface SignInDay {
  date: string
  signed_in: number
  refused: number
}

export interface Overview {
  users: number
  disabled_users: number
  locked_users: number
  two_factor_users: number
  clients: number
  sessions: number
  consents: number
  sign_ins: SignInDay[]
  recent: AuditEvent[]
}

/** A fixed token for an agent that acts for `user`. */
export interface AgentToken {
  id: string
  user: Reference
  name: string
  access: 'read' | 'write'
  /** The last characters of the token. */
  hint: string
  issued_at: string
  expires_at: string
  last_used_at: string | null
  expired: boolean
}

export interface AgentTokenInput {
  name: string
  access: 'read' | 'write'
  days: number
  password: string
}

/** A change an agent asked for. */
export interface AgentRequest {
  id: string
  tool: string
  arguments: Record<string, unknown>
  /** The account or application the call is about, while there is one. */
  target: Reference | null
  agent: string | null
  user: Reference | null
  asked_at: string
  status: 'queued' | 'waiting' | 'running' | 'done' | 'declined' | 'expired' | 'failed' | 'cancelled'
  decided_by: Reference | null
  decided_at: string | null
  note: string | null
  error: string | null
}

/** Someone asked to look at the dashboard of a deployment. */
export interface DashboardRequest {
  id: string
  target: Reference
  user: Reference
  reason: string
  ticket: string | null
  minutes: number
  asked_at: string
  /** How long it waits for an answer. */
  expires_at: string
  status: 'waiting' | 'active' | 'refused' | 'expired' | 'ended' | 'revoked'
  decided_by: Reference | null
  decided_at: string | null
  note: string | null
  ends_at: string | null
  /** What the caller may do with it now. */
  can_decide: boolean
  can_revoke: boolean
}

export interface DashboardMember {
  user: Reference
  may_ask: boolean
  may_approve: boolean
}

export interface DashboardTargetInput {
  name: string
  /** The address the application calls itself by. */
  resource: string
  max_minutes: number
  enabled: boolean
}

/** A deployment whose dashboard may be looked at. */
export interface DashboardTarget extends DashboardTargetInput {
  id: string
  members: DashboardMember[]
}

export interface Paging {
  limit?: number
  cursor?: string | null
}
export interface UserFilter {
  q?: string
  role?: string
  status?: string
}
export interface ClientFilter {
  q?: string
  status?: string
}
export interface AuditFilter {
  action?: string
  outcome?: string
  actor_id?: string
  target_id?: string
  q?: string
  from?: string
  to?: string
}
