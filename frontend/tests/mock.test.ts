import { describe, expect, it } from 'vitest'
import { createMockDriver } from '~/services/api/mockDriver'

const api = (role?: 'viewer' | 'admin') => createMockDriver({ role, delay: 0 })

describe('the mock driver', () => {
  it('pages through a list without losing or repeating a record', async () => {
    const seen: string[] = []
    let cursor: string | undefined
    do {
      const page = await api().users.list({ limit: 5, cursor })
      seen.push(...page.items.map((user) => user.email))
      cursor = page.next_cursor ?? undefined
    } while (cursor)
    expect(seen).toHaveLength(12)
    expect(new Set(seen).size).toBe(12)
  })

  it('refuses what the server refuses', async () => {
    const driver = api('admin')
    await expect(driver.users.invite({ email: 'bram@example.com', name: 'Twice', role: 'user' })).rejects.toMatchObject({ status: 422, fields: { email: expect.any(String) } })
    await expect(driver.users.show('nobody')).rejects.toMatchObject({ status: 404 })
  })

  it('shows a secret once: with the application that got it', async () => {
    const driver = api()
    const { client, secret } = await driver.clients.create({ name: 'Harbor', description: null, homepage_uri: null, logo_uri: null, confidential: true, redirect_uris: ['https://h.example/cb'], post_logout_redirect_uris: [], grant_types: ['authorization_code'], scopes: ['openid'] })
    expect(secret).toBeTruthy()
    expect(JSON.stringify(await driver.clients.show(client.id))).not.toContain(secret)
  })
})
