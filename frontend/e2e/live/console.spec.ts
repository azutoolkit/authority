import { createHmac } from 'node:crypto'
import { expect, test, type Page } from '@playwright/test'

// A super admin without a second factor, made for these tests. They change its second factor and leave it as it was.
const EMAIL = process.env.E2E_EMAIL!
const PASSWORD = process.env.E2E_PASSWORD!

test.describe.configure({ mode: 'serial' })

const problems: string[] = []
const heading = (page: Page, name: string) => page.getByRole('heading', { level: 1, name })

async function signIn(page: Page, path: string) {
  await page.goto(path)
  await page.getByLabel('Email').fill(EMAIL)
  await page.getByLabel('Password', { exact: true }).fill(PASSWORD)
  await page.getByRole('button', { name: 'Sign in', exact: true }).click()
}

/** What an authenticator app shows for *secret* (RFC 6238). */
function totp(secret: string, at = Date.now()): string {
  const bits = [...secret.replace(/[\s=]/g, '')].map((char) => 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567'.indexOf(char).toString(2).padStart(5, '0')).join('')
  const key = Buffer.from((bits.match(/.{8}/g) ?? []).map((byte) => parseInt(byte, 2)))
  const counter = Buffer.alloc(8)
  counter.writeBigUInt64BE(BigInt(Math.floor(at / 30_000)))
  const digest = createHmac('sha1', key).update(counter).digest()
  return String((digest.readUInt32BE(digest[19]! & 15) & 0x7fffffff) % 1_000_000).padStart(6, '0')
}

test.beforeEach(({ page }) => {
  problems.length = 0
  // The content policy speaks up here, too
  page.on('console', (message) => message.type() === 'error' && !/status of 401/.test(message.text()) && problems.push(message.text()))
  page.on('pageerror', (error) => problems.push(error.message))
})
test.afterEach(() => expect(problems).toEqual([]))

test('signing in comes back to the page that was asked for, and every page loads', async ({ page }) => {
  await signIn(page, '/ui/audit?action=session.')
  await expect(page).toHaveURL(/\/ui\/audit\?action=session\./)
  await expect(heading(page, 'Audit log')).toBeVisible()
  for (const [name, path] of Object.entries({ Overview: '', Users: 'users', Applications: 'clients', Scopes: 'scopes', Sessions: 'sessions', Permissions: 'consents', Settings: 'settings', Agents: 'agents', 'Your account': 'account' })) {
    await page.goto(`/ui/${path}`)
    await expect(heading(page, name)).toBeVisible()
    await expect(page.locator('[data-slot=skeleton]')).toHaveCount(0)
    await expect(page.getByRole('button', { name: 'Try again' })).toHaveCount(0)
  }
})

test('an application is registered, changed and deleted', async ({ page }) => {
  const name = `Harbor ${Date.now()}`
  await signIn(page, '/ui/clients/new')
  await page.getByLabel('Name', { exact: true }).fill(name)
  await page.getByLabel('Redirect addresses').fill('https://harbor.example.com/callback')
  await page.getByRole('button', { name: 'Register' }).click()
  await page.getByRole('dialog').getByRole('button', { name: /saved/i }).click()
  await expect(heading(page, name)).toBeVisible()

  await page.getByLabel('Description').fill('Where the ships are')
  await page.getByRole('button', { name: 'Save' }).click()
  await expect(page.getByText('Saved')).toBeVisible()
  await page.reload()
  await expect(page.getByLabel('Description')).toHaveValue('Where the ships are')

  await page.getByRole('button', { name: 'Delete' }).click()
  const dialog = page.getByRole('alertdialog').or(page.getByRole('dialog'))
  await dialog.getByRole('textbox').fill(name)
  await dialog.getByRole('button', { name: /Delete/ }).click()
  await expect(heading(page, 'Applications')).toBeVisible()
  await expect(page.getByText(name)).toHaveCount(0)
})

// Needs `authority worker` beside the server
test('an agent asks for a change, which happens once a person allows it', async ({ page, request }) => {
  await signIn(page, '/ui/agents?tab=tokens&new=yes')
  const dialog = page.getByRole('dialog')
  await dialog.getByLabel('Name').fill('Live test')
  await dialog.getByLabel('Access').click()
  await page.getByRole('option', { name: 'Read, and ask for changes' }).click()
  await dialog.getByLabel('Your password').fill(PASSWORD)
  await dialog.getByRole('button', { name: 'Make the token' }).click()
  const { mcpServers } = JSON.parse((await page.getByRole('dialog').locator('pre').textContent())!)
  await page.getByRole('dialog').getByRole('button', { name: /saved/i }).click()

  const email = `agent-${Date.now()}@example.com`
  const call = (method: string, params: object) =>
    request.post('/mcp', { headers: { ...mcpServers.authority.headers, Accept: 'application/json, text/event-stream' }, data: { jsonrpc: '2.0', id: 1, method, params } })
  const asked = await call('tools/call', { name: 'users_invite', arguments: { email, name: 'Asked For' } })
  expect(asked.status(), await asked.text()).toBe(200)

  await page.goto('/ui/agents')
  const card = page.getByRole('group', { name: 'Invite someone' }).filter({ hasText: email })
  await card.getByRole('button', { name: 'Allow' }).click()
  await expect(page.getByRole('row', { name: new RegExp(`Invite someone.*${email}.*done`) })).toBeVisible({ timeout: 20_000 })
  await page.goto(`/ui/users?q=${email}`)
  await expect(page.getByText(email)).toBeVisible()

  await page.goto('/ui/agents?tab=tokens')
  await page.getByRole('button', { name: 'Revoke Live test' }).first().click()
  await page.getByRole('alertdialog').getByRole('button', { name: 'Revoke' }).click()
  // The button alone is no sign: it is out of reach as soon as the question covers the page
  await expect(page.getByText('Live test is locked out')).toBeVisible()
  await expect(page.getByRole('button', { name: 'Revoke Live test' })).toHaveCount(0)
  expect((await call('tools/list', {})).status()).toBe(401)
})

test('a second factor is set up, asked for and turned off', async ({ page, browser }) => {
  await signIn(page, '/ui/account?tab=security')
  await page.getByRole('button', { name: 'Set it up' }).click()
  await page.getByLabel('Your password').fill(PASSWORD)
  await page.getByRole('dialog').getByRole('button', { name: 'Go on' }).click()
  await expect(page.getByRole('img', { name: /QR code/ })).toBeVisible()
  const secret = (await page.locator('code').first().innerText()).replace(/\s/g, '')
  await page.getByLabel('The code it shows').fill(totp(secret))
  await page.getByRole('button', { name: 'Turn it on' }).click()
  await expect(page.getByRole('dialog')).toContainText(/recovery codes/i)
  await page.getByRole('button', { name: 'I have saved them' }).click()

  const other = await (await browser.newContext()).newPage()
  await signIn(other, new URL('/ui/', page.url()).href)
  // A code works once, and the next one is taken a little early
  await other.getByLabel(/code/i).fill(totp(secret, Date.now() + 30_000))
  await other.getByRole('button', { name: /Go on|Continue|Sign in|Verify/ }).click()
  await expect(heading(other, 'Overview')).toBeVisible()
  await other.close()

  await page.getByRole('button', { name: 'Turn off' }).click()
  await page.getByLabel('Your password').fill(PASSWORD)
  await page.getByRole('dialog').getByRole('button', { name: /Turn it off/ }).click()
  await expect(page.getByRole('button', { name: 'Set it up' })).toBeVisible()
})

test('signing out ends the session', async ({ page }) => {
  await signIn(page, '/ui/')
  await expect(heading(page, 'Overview')).toBeVisible()
  await page.goto('/oauth/logout')
  await page.getByRole('button', { name: 'Sign out' }).click()
  await page.goto('/ui/')
  await expect(page).toHaveURL(/\/sign-in/)
})
