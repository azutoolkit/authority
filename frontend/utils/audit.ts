import type { AuditFilter } from '~/types/api'

/** The start of a local day (`2026-12-24`) as a moment, or of the day after it. */
export function dayStart(date: string | undefined, plusDays = 0): string | undefined {
  const parts = date?.match(/^(\d{4})-(\d{2})-(\d{2})$/)
  if (!parts) return undefined
  return new Date(Number(parts[1]), Number(parts[2]) - 1, Number(parts[3]) + plusDays).toISOString()
}

export const AUDIT_FIELDS = ['q', 'action', 'outcome', 'since', 'until', 'actor_id', 'target_id'] as const

/** What the page's address says, as the server reads it: whole local days, the last one included. */
export function auditFilter({ since, until, ...rest }: Partial<Record<(typeof AUDIT_FIELDS)[number], string>>): AuditFilter {
  return { ...rest, from: dayStart(since), to: dayStart(until, 1) }
}

/** The actions worth a filter of their own; a dot at the end stands for all below it. */
export const AUDIT_ACTIONS = [
  { value: 'session.', label: 'Signing in and out' },
  { value: 'user.', label: 'Accounts' },
  { value: 'user.role', label: 'Changes of role' },
  { value: 'mfa.', label: 'Second factors' },
  { value: 'client.', label: 'Applications' },
  { value: 'consent.', label: 'Permissions' },
  { value: 'agent_request.', label: 'Decisions about agents' },
  { value: 'agent_token.', label: 'Tokens of agents' },
  { value: 'dashboard_access.', label: 'Access to production' },
  { value: 'dashboard_target.', label: 'Deployments' },
  { value: 'scope.', label: 'Scopes' },
  { value: 'setting.', label: 'Settings' },
  { value: 'identity_provider.', label: 'Sign-in providers' },
  { value: 'signing_key.', label: 'Signing keys' },
  { value: 'audit.', label: 'Exports of this log' },
]
