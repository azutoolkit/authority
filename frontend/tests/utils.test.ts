import { describe, expect, it } from 'vitest'
import { auditFilter } from '~/utils/audit'
import { CLIENT_KINDS, clientForm, clientInput, grantLabel } from '~/utils/clients'
import { createMockDriver } from '~/services/api/mockDriver'
import { formatBrowser, formatDuration, formatMethods, formatRelative, lines } from '~/utils/format'
import { mergeQuery, readQuery } from '~/utils/query'
import { signInAddress } from '~/utils/signIn'

describe('format', () => {
  it('says how long ago, or how far off', () => {
    const now = Date.parse('2026-12-24T12:00:00Z')
    expect(formatRelative('2026-12-24T11:58:00Z', now)).toBe('2m ago')
    expect(formatRelative('2026-12-24T14:30:00Z', now)).toBe('in 2h 30m')
    expect(formatRelative('2026-12-24T11:59:58Z', now)).toBe('just now')
    expect(formatRelative(null, now)).toBe('never')
    expect(formatDuration(3 * 86_400_000)).toBe('3d')
  })
  it('names a browser, a way of signing in and the lines of a field', () => {
    expect(formatBrowser('Mozilla/5.0 (Windows NT 10.0) AppleWebKit/537.36 Chrome/143.0 Safari/537.36 Edg/143.0')).toBe('Edge on Windows')
    expect(formatBrowser('curl/8.5.0')).toBe('curl/8.5.0')
    expect(formatMethods(['pwd', 'otp', 'mfa'])).toBe('password + code')
    expect(lines(' a \n\n b')).toEqual(['a', 'b'])
  })
})

describe('the address', () => {
  it('holds the filters and keeps what else is in it', () => {
    expect(readQuery({ q: 'ada', role: '', tab: 'keys', status: ['a', 'b'] }, ['q', 'role', 'status'])).toEqual({ q: 'ada' })
    expect(mergeQuery({ q: 'ada', tab: 'keys' }, ['q', 'role'], { q: '', role: ' admin ' })).toEqual({ tab: 'keys', role: 'admin' })
  })
  it('is where signing in comes back to', () => {
    expect(signInAddress({ pathname: '/ui/users', search: '?q=a&role=admin' })).toBe('/sign-in?return_to=%2Fui%2Fusers%3Fq%3Da%26role%3Dadmin')
  })
})

it('reads the days of the audit log whole, the last one included', () => {
  const { from, to, action } = auditFilter({ since: '2026-12-24', until: '2026-12-24', action: 'user.' })
  expect(Date.parse(to!) - Date.parse(from!)).toBe(86_400_000)
  expect(action).toBe('user.')
  expect(auditFilter({ since: 'nonsense' }).from).toBeUndefined()
})

it('sends an application as the server reads it', () => {
  const input = clientInput({ ...clientForm(), name: ' Notes ', description: ' ', redirect_uris: 'https://a.example/cb\n\nhttps://b.example/cb\n' })
  expect(input).toMatchObject({ name: 'Notes', description: null, redirect_uris: ['https://a.example/cb', 'https://b.example/cb'], post_logout_redirect_uris: [] })
  // An application without a secret cannot act for itself
  expect(CLIENT_KINDS.filter((kind) => !kind.confidential && (kind.grant_types as readonly string[]).includes('client_credentials'))).toEqual([])
})

it('names every grant in words', async () => {
  const api = createMockDriver({ delay: 0 })
  for (const { name } of await api.clients.grantTypes()) expect(grantLabel(name)).not.toBe(name)
})
