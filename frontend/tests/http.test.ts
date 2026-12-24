import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { createHttp } from '~/services/api/http'

describe('createHttp', () => {
  const fetchStub = vi.fn()
  beforeEach(() => {
    fetchStub.mockReset().mockResolvedValue({})
    vi.stubGlobal('$fetch', fetchStub)
  })
  afterEach(() => vi.unstubAllGlobals())
  const lastCall = () => fetchStub.mock.calls.at(-1) as [string, Record<string, unknown>]

  it('leaves out what a filter does not say', async () => {
    await createHttp('')('GET', '/api/v1/users', { query: { q: '', role: undefined, cursor: null, status: 'locked', limit: 10 } })
    expect(lastCall()[0]).toBe('/api/v1/users')
    expect(lastCall()[1].query).toEqual({ status: 'locked', limit: 10 })
  })

  it('sends the header that the server asks of every change, and the cookie to this server only', async () => {
    await createHttp('')('POST', '/api/v1/users/1/disable')
    expect(lastCall()[1]).toMatchObject({ method: 'POST', credentials: 'same-origin', headers: { 'X-Requested-With': 'authority', Accept: 'application/json' } })
  })

  it('turns a refused call into an ApiError with the server’s code, message and fields', async () => {
    fetchStub.mockRejectedValue({ status: 422, data: { error: { code: 'validation_failed', message: 'Refused', details: { email: ['is taken'] } } } })
    await expect(createHttp('')('POST', '/api/v1/users')).rejects.toMatchObject({ code: 'validation_failed', status: 422, message: 'Refused', fields: { email: 'is taken' } })
  })

  it('says so when the server cannot be reached', async () => {
    fetchStub.mockRejectedValue(new TypeError('fetch failed'))
    await expect(createHttp('')('GET', '/api/v1/me')).rejects.toMatchObject({ code: 'network', status: 0 })
  })
})
