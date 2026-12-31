import type { AuthorityApi } from './contract'
import { filled } from './http'
import { ApiError, type AgentRequest, type AgentToken, type AuditEvent, type Client, type Consent, type DashboardRequest, type DashboardTarget, type GrantType, type Identity, type Me, type Page, type Paging, type Provider, type Role, type Scope, type Session, type Setting, type SigningKey, type User } from '~/types/api'

const MINUTE = 60_000
const HOUR = 60 * MINUTE
const DAY = 24 * HOUR

const NAMES = ['Ada Moreau', 'Bram Okafor', 'Chloé Lindqvist', 'Dmitri Sato', 'Esther Quispe', 'Farid Haddad', 'Greta Novak', 'Hiro Tanaka', 'Imani Diallo', 'Jonas Weber', 'Kavya Rao', 'Luca Ferri']

const GRANTS: GrantType[] = [
  { name: 'authorization_code', description: 'People sign in with a browser', needs_secret: false },
  { name: 'refresh_token', description: 'Stays signed in without asking again', needs_secret: false },
  { name: 'urn:ietf:params:oauth:grant-type:device_code', description: 'People sign in from a device without a browser', needs_secret: false },
  { name: 'urn:ietf:params:oauth:grant-type:token-exchange', description: 'Acts for people who allowed it, with the token another application holds for them', needs_secret: true },
  { name: 'client_credentials', description: 'The application acts for itself', needs_secret: true },
]

const setting = (name: string, kind: Setting['kind'], value: string, group: string, label: string, help: string, range?: [number, number]): Setting => ({
  name, kind, group, label, help, value, default: value, minimum: range?.[0] ?? null, maximum: range?.[1] ?? null, locked: false, variable: `AUTHORITY_${name.toUpperCase()}`,
})

const notFound = () => new ApiError('not_found', 'There is no such record', 404)
const invalid = (field: string, reason: string) => new ApiError('validation_failed', `${field} ${reason}`, 422, { [field]: [reason] })

export interface MockOptions {
  role?: Role
  /** Milliseconds every call takes. */
  delay?: number
  now?: number
}

/** The whole contract over made-up data in memory: the console without a server, and what its tests run on. */
export function createMockDriver({ role = 'super_admin', delay = 120, now = Date.now() }: MockOptions = {}): AuthorityApi {
  let counter = 0
  const newId = () => `01MOCK${String(++counter).padStart(20, '0')}`
  const ago = (ms: number) => new Date(now - ms).toISOString()

  const users: User[] = NAMES.map((name, i) => ({
    id: newId(),
    name,
    email: `${name.split(' ')[0]!.normalize('NFD').replace(/[^a-z]/gi, '').toLowerCase()}@example.com`,
    role: i === 0 ? role : i === 1 ? 'admin' : i === 2 ? 'viewer' : 'user',
    status: i === 5 ? 'locked' : i === 8 ? 'disabled' : 'active',
    email_verified: i !== 9,
    has_password: i !== 7,
    two_factor: i % 3 === 0,
    locked_until: i === 5 ? ago(-9 * MINUTE) : null,
    disabled_at: i === 8 ? ago(3 * DAY) : null,
    last_signed_in_at: i === 9 ? null : ago(i * 7 * HOUR + 4 * MINUTE),
    created_at: ago((40 + i * 11) * DAY),
  }))
  const self = users[0]!

  const client = (name: string, extra: Partial<Client> = {}): Client => ({
    id: newId(), name, confidential: true, enabled: true, description: null, homepage_uri: null, logo_uri: null,
    redirect_uris: ['https://app.example.com/callback'], post_logout_redirect_uris: ['https://app.example.com/'],
    grant_types: ['authorization_code', 'refresh_token'], scopes: ['openid', 'profile', 'email'],
    secret_changed_at: ago(20 * DAY), previous_secret_expires_at: null, created_at: ago(90 * DAY), updated_at: ago(20 * DAY), ...extra,
  })
  const clients: Client[] = [
    client('Field Notes', { description: 'Shared notebooks', homepage_uri: 'https://notes.example.com' }),
    client('Ledger mobile', { confidential: false, redirect_uris: ['com.example.ledger:/callback'], secret_changed_at: null }),
    client('Nightly import', { grant_types: ['client_credentials'], redirect_uris: [], post_logout_redirect_uris: [], scopes: ['reports:write'] }),
    client('Old dashboard', { enabled: false }),
  ]

  const STANDARD: Scope[] = [
    ['openid', 'Know who you are: your account, name and email address'],
    ['profile', 'See your name and picture'],
    ['email', 'See your email address'],
    ['offline_access', 'Keep access while you are not using it'],
    ['authority:read', 'Read accounts, applications and the audit log of this server for you, as far as you may'],
    ['authority:write', 'Ask for changes to accounts and applications of this server for you; a person decides each one'],
  ].map(([name, description]) => ({ id: null, name: name!, description: description!, standard: true }))
  const scopes: Scope[] = [
    { id: newId(), name: 'reports:read', description: 'Read your reports', standard: false },
    { id: newId(), name: 'reports:write', description: 'Create and change reports', standard: false },
  ]

  const reference = (record: { id: string; name: string; email?: string }) => ({ id: record.id, name: record.email ?? record.name })
  const AGENTS = ['Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 Chrome/140.0 Safari/537.36', 'Mozilla/5.0 (iPhone; CPU iPhone OS 19_0 like Mac OS X) Version/19.0 Mobile Safari/604.1', 'Mozilla/5.0 (X11; Linux x86_64; rv:143.0) Gecko/20100101 Firefox/143.0']
  let sessions: Session[] = [0, 0, 1, 2, 3, 4, 6].map((owner, i) => ({
    id: newId(), user: reference(users[owner]!), methods: users[owner]!.two_factor ? ['pwd', 'otp', 'mfa'] : ['pwd'],
    ip: `203.0.113.${10 + i}`, user_agent: AGENTS[i % 3]!, current: i === 0,
    authenticated_at: ago((i + 1) * 50 * MINUTE), last_seen_at: ago(i * 6 * MINUTE), expires_at: ago(-10 * HOUR),
  }))
  let consents: Consent[] = [[0, 0], [0, 1], [2, 0], [3, 1], [6, 0]].map(([user, application], i) => ({
    id: newId(), user: reference(users[user!]!), client: reference(clients[application!]!), scopes: ['openid', 'profile', 'email'], granted_at: ago((i + 1) * 3 * DAY),
  }))
  const identities = new Map<string, Identity[]>([
    [self.id, [{ id: newId(), provider: 'github', label: 'GitHub', email: self.email, last_used_at: ago(2 * DAY), created_at: ago(30 * DAY) }]],
    [users[7]!.id, [{ id: newId(), provider: 'google', label: 'Google', email: users[7]!.email, last_used_at: ago(5 * HOUR), created_at: ago(60 * DAY) }]],
  ])

  const events: AuditEvent[] = []
  const record = (action: string, target?: { type: string; id: string | null; name: string }, detail: unknown = null, outcome: AuditEvent['outcome'] = 'ok', actor = self, at = 0) => {
    events.unshift({
      id: newId(), action, outcome, actor_type: 'user', actor_id: actor.id, actor_name: actor.email, agent_id: null, agent_name: null,
      target_type: target?.type ?? null, target_id: target?.id ?? null, target_name: target?.name ?? null,
      detail, ip: '203.0.113.10', request_id: `req-${counter}`, created_at: at ? ago(at) : new Date().toISOString(),
    })
  }
  const user = (u: User) => ({ type: 'user', id: u.id, name: u.email })
  const application = (c: Client) => ({ type: 'client', id: c.id, name: c.name })
  for (let i = 70; i > 0; i--) {
    const actor = users[i % 7]!
    if (i % 9 === 0) record('user.role', user(users[(i + 2) % 12]!), { from: 'user', to: 'viewer' }, 'ok', self, i * 3 * HOUR)
    else if (i % 11 === 0) record('client.update', application(clients[i % 4]!), { name: clients[i % 4]!.name }, 'ok', users[1]!, i * 3 * HOUR)
    else record('session.sign_in', user(actor), { method: 'pwd' }, i % 8 === 0 ? 'refused' : 'ok', actor, i * 3 * HOUR)
  }

  const settings: Setting[] = [
    setting('password_min_length', 'number', '12', 'Sign-in', 'Shortest password', 'Characters a new password needs. Existing passwords keep working.', [8, 72]),
    setting('lockout_threshold', 'number', '5', 'Sign-in', 'Failed sign-ins before a lock', 'Wrong passwords in a row that lock an account for a while.', [3, 100]),
    setting('two_factor_console', 'flag', 'false', 'Sign-in', 'Second factor for the console', 'Everyone who uses the console sets up an authenticator app before anything else.'),
    { ...setting('session_hours', 'number', '12', 'Sessions', 'Session lifetime in hours', 'A person signs in again after this long, whatever they do.', [1, 720]), value: '8', locked: true },
    setting('sign_up', 'flag', 'false', 'Accounts', 'People may sign up', 'Shows a sign-up page. Off, only administrators make accounts.'),
    setting('access_token_minutes', 'number', '15', 'Tokens', 'Access token lifetime in minutes', 'An application that checks tokens by itself accepts one until it expires.', [1, 1440]),
  ]
  const providers: Provider[] = ['Google', 'GitHub', 'Apple', 'Microsoft', 'Discord', 'LinkedIn', 'Facebook'].map((label) => {
    const name = label.toLowerCase()
    const configured = name === 'github'
    return { name, label, configured, enabled: configured, client_id: configured ? 'Iv1.mock' : null, tenant: null, callback: `https://id.example.com/sign-in/with/${name}/callback`, updated_at: configured ? ago(30 * DAY) : null }
  })
  let keys: SigningKey[] = [{ id: 'mock-key-2', signing: true, signs_from: ago(12 * DAY) }, { id: 'mock-key-1', signing: false, signs_from: ago(100 * DAY) }]

  let tokens: AgentToken[] = [[0, 'Laptop assistant', 'write', 3 * MINUTE], [1, 'Weekly report', 'read', 26 * HOUR], [2, 'Trial', 'read', 0]].map(([owner, name, access, used], i) => ({
    id: newId(), user: reference(users[owner as number]!), name: name as string, access: access as AgentToken['access'], hint: `Mk${i}7`,
    issued_at: ago((i + 2) * 9 * DAY), expires_at: ago((i === 2 ? 1 : -30) * DAY), last_used_at: used ? ago(used as number) : null, expired: i === 2,
  }))
  const request = (tool: string, args: Record<string, unknown>, asked: number, extra: Partial<AgentRequest> = {}): AgentRequest => ({
    id: newId(), tool, arguments: args, target: args.id ? reference([...users, ...clients].find((one) => one.id === args.id)!) : null, agent: 'Laptop assistant', user: reference(self), asked_at: ago(asked), status: 'waiting', decided_by: null, decided_at: null, note: null, error: null, ...extra,
  })
  const requests: AgentRequest[] = [
    request('users_unlock', { id: users[5]!.id }, 4 * MINUTE),
    request('users_invite', { email: 'noor@example.com', name: 'Noor Haddad' }, 21 * MINUTE),
    request('applications_disable', { id: clients[3]!.id }, 2 * DAY, { status: 'done', decided_by: reference(users[1]!), decided_at: ago(2 * DAY - HOUR) }),
    request('users_end_sessions', { id: users[4]!.id }, 5 * DAY, { status: 'declined', decided_by: reference(self), decided_at: ago(5 * DAY - HOUR), note: 'Ask them first' }),
  ]
  let targets: DashboardTarget[] = [['ledger-production', [[1, true, true], [4, true, false], [0, false, true]]], ['ledger-staging', [[4, true, true], [0, true, true]]]].map(([name, members]) => ({
    id: newId(), name: name as string, resource: `https://${name}.example.com`, max_minutes: 240, enabled: true,
    members: (members as [number, boolean, boolean][]).map(([who, may_ask, may_approve]) => ({ user: reference(users[who]!), may_ask, may_approve })),
  }))
  const look = (who: number, reason: string, asked: number, extra: Partial<DashboardRequest> = {}): DashboardRequest => ({
    id: newId(), target: reference(targets[0]!), user: reference(users[who]!), reason, ticket: null, minutes: 60, asked_at: ago(asked), expires_at: ago(asked - 4 * HOUR), status: 'waiting',
    decided_by: null, decided_at: null, note: null, ends_at: null, can_decide: false, can_revoke: false, ...extra,
  })
  // Someone without a role has nothing to do with them here
  const looks: DashboardRequest[] = role === 'user' ? [] : [
    look(4, 'Checkout answers 500 for some orders', 6 * MINUTE, { ticket: 'OPS-218', can_decide: true, can_revoke: true }),
    look(1, 'Slow query after the release', 25 * MINUTE, { status: 'active', decided_by: reference(self), decided_at: ago(20 * MINUTE), ends_at: ago(-40 * MINUTE), can_revoke: true }),
    look(4, 'Curious about the numbers', 3 * DAY, { status: 'refused', decided_by: reference(self), decided_at: ago(3 * DAY - HOUR), note: 'Use staging for that' }),
    look(1, 'Jobs pile up in the mail queue', 6 * DAY, { status: 'ended', decided_by: reference(self), decided_at: ago(6 * DAY - HOUR), ends_at: ago(6 * DAY - 2 * HOUR) }),
  ]
  record('user.unlock', user(users[3]!), null, 'ok', self, 90 * MINUTE)
  Object.assign(events[0]!, { agent_id: tokens[0]!.id, agent_name: tokens[0]!.name })

  let recoveryCodes = self.two_factor ? 8 : 0
  const answer = async <T>(work: () => T): Promise<T> => {
    if (delay) await new Promise((resolve) => setTimeout(resolve, delay))
    return structuredClone(work())
  }
  const find = <T extends { id: string | null }>(list: T[], id: string): T => {
    const found = list.find((item) => item.id === id)
    if (!found) throw notFound()
    return found
  }
  const page = <T extends { id: string }>(list: T[], { cursor, limit = 50 }: Paging): Page<T> => {
    const start = cursor ? list.findIndex((item) => item.id === cursor) + 1 : 0
    const items = list.slice(start, start + limit)
    return { items, next_cursor: start + limit < list.length ? items.at(-1)!.id : null }
  }
  const has = (text: string | null | undefined, part?: string) => !part || !!text?.toLowerCase().includes(part.toLowerCase())
  /** The server refuses what the caller's role does not allow. */
  const administer = (needed: Role = 'admin') => {
    if (role !== 'super_admin' && role !== needed) throw new ApiError('forbidden', 'Your role does not allow this', 403)
  }
  const prove = (password: string) => {
    if (password === 'wrong') throw new ApiError('password_required', 'The password is not right', 403)
  }
  const change = <T extends object>(record: T, values: Partial<T>): T => Object.assign(record, values)
  const newCodes = () => {
    recoveryCodes = 10
    return Array.from({ length: 10 }, (_, i) => `mock-${String(i + 1).padStart(2, '0')}ab-cdef`)
  }

  return {
    me: {
      show: () => answer((): Me => ({ user: self, session: sessions.find((s) => s.current)!, two_factor_required: false, recovery_codes_left: recoveryCodes, password_needed: true, server: { issuer: 'https://id.example.com', version: '2.0.0' } })),
      rename: (name) => answer(() => {
        if (!name.trim()) throw invalid('name', 'must be 1 to 100 characters')
        return change(self, { name })
      }),
      changeEmail: (email, password) => answer(() => (prove(password), change(self, { email, email_verified: false }))),
      changePassword: (password, current) => answer(() => {
        prove(current)
        if (password.length < 12) throw invalid('password', 'must have at least 12 characters')
      }),
      sessions: () => answer(() => sessions.filter((s) => s.user.id === self.id)),
      endSession: (id) => answer(() => void (sessions = sessions.filter((s) => s.id !== id))),
      endOtherSessions: () => answer(() => {
        const before = sessions.length
        sessions = sessions.filter((s) => s.current || s.user.id !== self.id)
        return before - sessions.length
      }),
      consents: () => answer(() => consents.filter((c) => c.user.id === self.id)),
      revokeConsent: (id) => answer(() => void (consents = consents.filter((c) => c.id !== id))),
      identities: () => answer(() => identities.get(self.id) ?? []),
      disconnect: (id, password) => answer(() => {
        prove(password)
        identities.set(self.id, (identities.get(self.id) ?? []).filter((i) => i.id !== id))
      }),
      startTwoFactor: (password) => answer(() => (prove(password), { secret: 'JBSWY3DPEHPK3PXPJBSWY3DPEHPK3PXP', uri: `otpauth://totp/Authority:${self.email}?secret=JBSWY3DPEHPK3PXPJBSWY3DPEHPK3PXP&issuer=Authority` })),
      confirmTwoFactor: (code) => answer(() => {
        if (!/^\d{6}$/.test(code)) throw invalid('code', 'is not right')
        self.two_factor = true
        return newCodes()
      }),
      renewRecoveryCodes: (password) => answer(() => (prove(password), newCodes())),
      disableTwoFactor: (password) => answer(() => {
        prove(password)
        self.two_factor = false
        recoveryCodes = 0
      }),
    },
    overview: () => answer(() => ({
      users: users.length,
      disabled_users: users.filter((u) => u.status === 'disabled').length,
      locked_users: users.filter((u) => u.status === 'locked').length,
      two_factor_users: users.filter((u) => u.two_factor).length,
      clients: clients.length,
      sessions: sessions.length,
      consents: consents.length,
      sign_ins: Array.from({ length: 14 }, (_, i) => ({ date: ago((13 - i) * DAY).slice(0, 10), signed_in: [18, 22, 19, 7, 5, 24, 27, 25, 21, 20, 6, 4, 26, 31][i]!, refused: [1, 0, 2, 0, 0, 3, 1, 9, 1, 0, 0, 1, 2, 1][i]! })),
      recent: events.filter((e) => e.action !== 'session.sign_in' || e.outcome !== 'ok').slice(0, 10),
    })),
    users: {
      list: ({ q, role: wanted, status, ...paging }) => answer(() => page(users.filter((u) => (has(u.name, q) || has(u.email, q)) && (!wanted || u.role === wanted) && (!status || (status === 'unverified' ? !u.email_verified : u.status === status))), paging)),
      show: (id) => answer(() => find(users, id)),
      invite: (input) => answer(() => {
        administer()
        if (!input.email.includes('@')) throw invalid('email', 'is not an email address')
        if (users.some((u) => u.email === input.email)) throw invalid('email', 'has an account already')
        const made: User = { ...self, ...input, id: newId(), status: 'active', email_verified: false, has_password: false, two_factor: false, last_signed_in_at: null, created_at: new Date().toISOString() }
        users.unshift(made)
        record('user.create', user(made), { role: input.role })
        return made
      }),
      update: (id, input) => answer(() => (administer(), change(find(users, id), input))),
      setRole: (id, wanted) => answer(() => {
        administer()
        const found = find(users, id)
        record('user.role', user(found), { from: found.role, to: wanted })
        return change(found, { role: wanted })
      }),
      disable: (id) => answer(() => {
        administer()
        const found = find(users, id)
        sessions = sessions.filter((s) => s.user.id !== id)
        record('user.disable', user(found))
        return change(found, { status: 'disabled', disabled_at: new Date().toISOString() })
      }),
      enable: (id) => answer(() => (administer(), record('user.enable', user(find(users, id))), change(find(users, id), { status: 'active', disabled_at: null }))),
      unlock: (id) => answer(() => (administer(), change(find(users, id), { status: 'active', locked_until: null }))),
      sendPasswordLink: (id) => answer(() => (administer(), record('user.password_link', user(find(users, id))))),
      removeTwoFactor: (id) => answer(() => (administer(), void change(find(users, id), { two_factor: false }))),
      endSessions: (id) => answer(() => {
        administer()
        const before = sessions.length
        sessions = sessions.filter((s) => s.user.id !== id)
        return before - sessions.length
      }),
      identities: (id) => answer(() => identities.get(id) ?? []),
      remove: (id) => answer(() => {
        administer()
        const found = find(users, id)
        users.splice(users.indexOf(found), 1)
        record('user.delete', user(found))
      }),
    },
    clients: {
      list: ({ q, status, ...paging }) => answer(() => page(clients.filter((c) => (has(c.name, q) || c.id === q) && (!status || c.enabled === (status === 'enabled'))), paging)),
      show: (id) => answer(() => find(clients, id)),
      create: (input) => answer(() => {
        administer()
        if (!input.name.trim()) throw invalid('name', 'must be 1 to 100 characters')
        const made = client(input.name, { ...input, created_at: new Date().toISOString(), updated_at: new Date().toISOString() })
        clients.unshift(made)
        record('client.create', application(made))
        return { client: made, secret: input.confidential ? 'authority_cs_mock_shown_once' : null }
      }),
      update: (id, input) => answer(() => {
        administer()
        if (!input.name.trim()) throw invalid('name', 'must be 1 to 100 characters')
        record('client.update', application(find(clients, id)))
        return change(find(clients, id), { ...input, updated_at: new Date().toISOString() })
      }),
      renewSecret: (id, hours) => answer(() => {
        administer()
        const found = change(find(clients, id), { secret_changed_at: new Date().toISOString(), previous_secret_expires_at: hours ? new Date(Date.now() + hours * HOUR).toISOString() : null })
        record('client.secret', application(found), { overlap_hours: hours })
        return { client: found, secret: 'authority_cs_mock_shown_once' }
      }),
      disable: (id) => answer(() => (administer(), record('client.disable', application(find(clients, id))), change(find(clients, id), { enabled: false }))),
      enable: (id) => answer(() => (administer(), record('client.enable', application(find(clients, id))), change(find(clients, id), { enabled: true }))),
      remove: (id) => answer(() => {
        administer()
        record('client.delete', application(find(clients, id)))
        clients.splice(clients.indexOf(find(clients, id)), 1)
      }),
      grantTypes: () => answer(() => GRANTS),
    },
    scopes: {
      list: () => answer(() => [...STANDARD, ...scopes]),
      create: (input) => answer(() => {
        administer()
        if (!/^[a-z0-9][\w:./-]{0,99}$/i.test(input.name)) throw invalid('name', 'must be 1 to 100 letters, digits or : . _ / -')
        const made = { ...input, id: newId(), standard: false }
        scopes.push(made)
        return made
      }),
      describe: (id, description) => answer(() => (administer(), change(find(scopes, id), { description }))),
      remove: (id) => answer(() => {
        administer()
        const found = find(scopes, id)
        const used = clients.filter((c) => c.scopes.includes(found.name)).map((c) => c.name)
        if (used.length) throw new ApiError('conflict', `${used.join(', ')} may still ask for ${found.name}`, 409)
        scopes.splice(scopes.indexOf(found), 1)
      }),
    },
    sessions: {
      list: ({ user_id, ...paging }) => answer(() => page(sessions.filter((s) => !user_id || s.user.id === user_id), paging)),
      end: (id) => answer(() => (administer(), void (sessions = sessions.filter((s) => s.id !== id)))),
    },
    consents: {
      list: ({ user_id, client_id, ...paging }) => answer(() => page(consents.filter((c) => (!user_id || c.user.id === user_id) && (!client_id || c.client.id === client_id)), paging)),
      revoke: (id) => answer(() => (administer(), void (consents = consents.filter((c) => c.id !== id)))),
    },
    agents: {
      tokens: ({ user_id, ...paging }) => answer(() => page(tokens.filter((t) => !user_id || t.user.id === user_id), paging)),
      createToken: ({ password, days, ...input }) => answer(() => {
        prove(password)
        if (!input.name.trim()) throw invalid('name', 'must be 1 to 60 characters on one line')
        const token: AgentToken = { ...input, id: newId(), user: reference(self), hint: 'x9Qf', issued_at: new Date().toISOString(), expires_at: new Date(Date.now() + days * DAY).toISOString(), last_used_at: null, expired: false }
        tokens = [token, ...tokens]
        return { token, secret: 'agt_mock_shown_once_x9Qf' }
      }),
      revokeToken: (id, own) => answer(() => {
        if (!own) administer()
        tokens = tokens.filter((t) => t.id !== id)
      }),
      requests: () => answer(() => requests),
      decide: (id, allow, note) => answer(() => {
        administer()
        const found = find(requests, id)
        if (found.status !== 'waiting') throw new ApiError('conflict', 'This request does not wait for a decision any more', 409)
        change(found, { status: allow ? 'done' : 'declined', decided_by: reference(self), decided_at: new Date().toISOString(), note: note || null })
      }),
    },
    dashboards: {
      requests: () => answer(() => looks),
      approve: (id, password, note) => answer(() => {
        prove(password)
        const found = find(looks, id)
        if (!found.can_decide) throw new ApiError('conflict', 'It was decided already, or waited too long', 409)
        change(found, { status: 'active', can_decide: false, decided_by: reference(self), decided_at: new Date().toISOString(), ends_at: new Date(Date.now() + found.minutes * MINUTE).toISOString(), note: note || null })
      }),
      refuse: (id, note) => answer(() => {
        const found = find(looks, id)
        if (!found.can_decide) throw new ApiError('conflict', 'It was decided already, or waited too long', 409)
        change(found, { status: 'refused', can_decide: false, can_revoke: false, decided_by: reference(self), decided_at: new Date().toISOString(), note: note || null })
      }),
      revoke: (id) => answer(() => void change(find(looks, id), { status: 'revoked', can_decide: false, can_revoke: false })),
      targets: () => answer(() => targets),
      createTarget: (input) => answer(() => {
        administer('super_admin')
        if (targets.some((t) => t.name === input.name)) throw new ApiError('conflict', 'There is a target with this name or address already', 409)
        const target: DashboardTarget = { ...input, id: newId(), members: [] }
        targets = [...targets, target]
        return target
      }),
      updateTarget: (id, input) => answer(() => (administer('super_admin'), change(find(targets, id), input))),
      removeTarget: (id) => answer(() => (administer('super_admin'), find(targets, id), void (targets = targets.filter((t) => t.id !== id)))),
      setMember: (id, { email, may_ask, may_approve }) => answer(() => {
        administer('super_admin')
        const target = find(targets, id)
        const person = users.find((u) => u.email === email.trim().toLowerCase())
        if (!person) throw invalid('email', 'is no account here')
        const others = target.members.filter((m) => m.user.id !== person.id)
        return change(target, { members: may_ask || may_approve ? [...others, { user: reference(person), may_ask, may_approve }] : others })
      }),
    },
    audit: {
      list: ({ action, outcome, actor_id, target_id, q, from, to, ...paging }) => answer(() => page(events.filter((e) =>
        (!action || (action.endsWith('.') ? e.action.startsWith(action) : e.action === action)) && (!outcome || e.outcome === outcome) &&
        (!actor_id || e.actor_id === actor_id) && (!target_id || e.target_id === target_id) && (has(e.actor_name, q) || has(e.agent_name, q) || has(e.target_name, q)) &&
        (!from || e.created_at! >= from) && (!to || e.created_at! < to)), paging)),
      exportUrl: (filter, format) => `data:text/plain,${encodeURIComponent(JSON.stringify(filled({ ...filter, format })))}`,
    },
    settings: {
      list: () => answer(() => settings),
      change: (name, value) => answer(() => {
        administer()
        const found = settings.find((s) => s.name === name)
        if (!found) throw notFound()
        if (found.kind === 'number' && (!/^\d+$/.test(value) || +value < found.minimum! || +value > found.maximum!)) throw invalid('value', `must be between ${found.minimum} and ${found.maximum}`)
        record('setting.change', { type: 'setting', id: name, name }, { from: found.value, to: value })
        return change(found, { value })
      }),
      reset: (name) => answer(() => {
        administer()
        const found = settings.find((s) => s.name === name)
        if (!found) throw notFound()
        return change(found, { value: found.default })
      }),
    },
    providers: {
      list: () => answer(() => providers),
      save: (name, input) => answer(() => {
        administer()
        const found = providers.find((p) => p.name === name)
        if (!found) throw notFound()
        if (!found.configured && !input.secret) throw invalid('secret', 'is needed')
        return change(found, { configured: true, enabled: input.enabled, client_id: input.client_id, tenant: input.tenant ?? null, updated_at: new Date().toISOString() })
      }),
      remove: (name) => answer(() => (administer(), void change(providers.find((p) => p.name === name)!, { configured: false, enabled: false, client_id: null }))),
    },
    signingKeys: {
      list: () => answer(() => keys),
      rotate: (immediately) => answer(() => {
        administer('super_admin')
        const made = { id: `mock-key-${++counter}`, signing: immediately, signs_from: new Date(Date.now() + (immediately ? 0 : 10 * MINUTE)).toISOString() }
        keys = immediately ? [made] : [made, ...keys]
        return keys
      }),
    },
  }
}
