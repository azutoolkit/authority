import type { AuthorityApi } from './contract'
import { filled, type Http } from './http'
import type { AgentRequest, Consent, DashboardRequest, DashboardTarget, Identity, Provider, Scope, Session, Setting, SigningKey, GrantType } from '~/types/api'

const id = encodeURIComponent

/** The administration API of the server, `/api/v1`. */
export function createLiveDriver(http: Http, base = '/api/v1'): AuthorityApi {
  const get = <T>(path: string, query?: object) => http<T>('GET', base + path, { query: query as Record<string, string | undefined> })
  const post = <T>(path: string, body?: unknown) => http<T>('POST', base + path, { body })
  const put = <T>(path: string, body?: unknown) => http<T>('PUT', base + path, { body })
  const patch = <T>(path: string, body?: unknown) => http<T>('PATCH', base + path, { body })
  const remove = <T = void>(path: string) => http<T>('DELETE', base + path)
  const items = async <T>(path: string) => (await get<{ items: T[] }>(path)).items
  const ended = async (path: string) => (await remove<{ ended: number }>(path)).ended

  return {
    me: {
      show: () => get('/me'),
      rename: (name) => patch('/me', { name }),
      changeEmail: (email, password) => put('/me/email', { email, password }),
      changePassword: (password, current_password) => put('/me/password', { password, current_password }),
      sessions: () => items<Session>('/me/sessions'),
      endSession: (session) => remove(`/me/sessions/${id(session)}`),
      endOtherSessions: () => ended('/me/sessions'),
      consents: () => items<Consent>('/me/consents'),
      revokeConsent: (consent) => remove(`/me/consents/${id(consent)}`),
      identities: () => items<Identity>('/me/identities'),
      disconnect: (identity, password) => post(`/me/identities/${id(identity)}/disconnect`, { password }),
      startTwoFactor: (password) => post('/me/two-factor', { password }),
      confirmTwoFactor: async (code) => (await post<{ recovery_codes: string[] }>('/me/two-factor/confirm', { code })).recovery_codes,
      renewRecoveryCodes: async (password) => (await post<{ recovery_codes: string[] }>('/me/two-factor/recovery-codes', { password })).recovery_codes,
      disableTwoFactor: (password) => post('/me/two-factor/disable', { password }),
    },
    overview: () => get('/overview'),
    users: {
      list: (filter) => get('/users', filter),
      show: (user) => get(`/users/${id(user)}`),
      invite: (input) => post('/users', input),
      update: (user, input) => patch(`/users/${id(user)}`, input),
      setRole: (user, role) => put(`/users/${id(user)}/role`, { role }),
      disable: (user) => post(`/users/${id(user)}/disable`),
      enable: (user) => post(`/users/${id(user)}/enable`),
      unlock: (user) => post(`/users/${id(user)}/unlock`),
      sendPasswordLink: (user) => post(`/users/${id(user)}/password-link`),
      removeTwoFactor: (user) => remove(`/users/${id(user)}/two-factor`),
      endSessions: (user) => ended(`/users/${id(user)}/sessions`),
      identities: (user) => items<Identity>(`/users/${id(user)}/identities`),
      remove: (user) => remove(`/users/${id(user)}`),
    },
    clients: {
      list: (filter) => get('/clients', filter),
      show: (client) => get(`/clients/${id(client)}`),
      create: (input) => post('/clients', input),
      update: (client, input) => put(`/clients/${id(client)}`, input),
      renewSecret: (client, overlap_hours) => post(`/clients/${id(client)}/secret`, { overlap_hours }),
      disable: (client) => post(`/clients/${id(client)}/disable`),
      enable: (client) => post(`/clients/${id(client)}/enable`),
      remove: (client) => remove(`/clients/${id(client)}`),
      grantTypes: () => items<GrantType>('/grant-types'),
    },
    scopes: {
      list: () => items<Scope>('/scopes'),
      create: (input) => post('/scopes', input),
      describe: (scope, description) => patch(`/scopes/${id(scope)}`, { description }),
      remove: (scope) => remove(`/scopes/${id(scope)}`),
    },
    sessions: {
      list: (filter) => get('/sessions', filter),
      end: (session) => remove(`/sessions/${id(session)}`),
    },
    consents: {
      list: (filter) => get('/consents', filter),
      revoke: (consent) => remove(`/consents/${id(consent)}`),
    },
    agents: {
      tokens: (filter) => get('/agent-tokens', filter),
      createToken: (input) => post('/me/agent-tokens', input),
      revokeToken: (token, own) => remove(`${own ? '/me' : ''}/agent-tokens/${id(token)}`),
      requests: () => items<AgentRequest>('/agent-requests'),
      decide: (request, allow, note) => post(`/agent-requests/${id(request)}/${allow ? 'allow' : 'decline'}`, { note }),
    },
    dashboards: {
      requests: () => items<DashboardRequest>('/dashboard-requests'),
      approve: (request, password, note) => post(`/dashboard-requests/${id(request)}/approve`, { password, note }),
      refuse: (request, note) => post(`/dashboard-requests/${id(request)}/refuse`, { note }),
      revoke: (request) => post(`/dashboard-requests/${id(request)}/revoke`),
      targets: () => items<DashboardTarget>('/dashboard-targets'),
      createTarget: (input) => post('/dashboard-targets', input),
      updateTarget: (target, input) => put(`/dashboard-targets/${id(target)}`, input),
      removeTarget: (target) => remove(`/dashboard-targets/${id(target)}`),
      setMember: (target, member) => put(`/dashboard-targets/${id(target)}/members`, member),
    },
    audit: {
      list: (filter) => get('/audit-events', filter),
      exportUrl: (filter, format) => {
        const query = new URLSearchParams(Object.entries(filled({ ...filter, format })).map(([name, value]) => [name, String(value)]))
        return `${base}/audit-events/export?${query}`
      },
    },
    settings: {
      list: () => items<Setting>('/settings'),
      change: (name, value) => put(`/settings/${id(name)}`, { value }),
      reset: (name) => remove(`/settings/${id(name)}`),
    },
    providers: {
      list: () => items<Provider>('/identity-providers'),
      save: (name, input) => put(`/identity-providers/${id(name)}`, input),
      remove: (name) => remove(`/identity-providers/${id(name)}`),
    },
    signingKeys: {
      list: () => items<SigningKey>('/signing-keys'),
      rotate: async (immediately) => (await post<{ items: SigningKey[] }>('/signing-keys', { immediately })).items,
    },
  }
}
