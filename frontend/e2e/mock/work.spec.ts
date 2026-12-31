import { expect, test } from '@playwright/test'

test('an administrator invites someone and disables the account', async ({ page }) => {
  await page.goto('/ui/users')
  await page.getByRole('button', { name: 'Invite' }).click()
  const dialog = page.getByRole('dialog')
  await dialog.getByLabel('Email').fill('bram@example.com')
  await dialog.getByLabel('Name').fill('Mia Laurent')
  await dialog.getByRole('button', { name: 'Send invitation' }).click()
  await expect(dialog.getByLabel('Email')).toHaveAccessibleDescription('Email has an account already')

  await dialog.getByLabel('Email').fill('mia@example.com')
  await dialog.getByRole('button', { name: 'Send invitation' }).click()
  await expect(page.getByRole('heading', { level: 1, name: 'Mia Laurent' })).toBeVisible()

  await page.getByRole('button', { name: 'Disable' }).click()
  await page.getByRole('alertdialog').or(page.getByRole('dialog')).getByRole('button', { name: 'Disable' }).click()
  await expect(page.getByRole('button', { name: 'Enable' })).toBeVisible()
})

test('a filter is in the address and survives a reload', async ({ page }) => {
  await page.goto('/ui/users')
  await page.getByLabel('Name or email').fill('chlo')
  await page.getByRole('button', { name: 'Apply' }).click()
  await expect(page).toHaveURL(/q=chlo/)
  await page.reload()
  await expect(page.getByLabel('Name or email')).toHaveValue('chlo')
  await expect(page.getByRole('row')).toHaveCount(2)
})

test('a new application shows its secret once', async ({ page }) => {
  await page.goto('/ui/clients/new')
  await page.getByLabel('Name', { exact: true }).fill('Harbor')
  await page.getByLabel('Redirect addresses').fill('https://harbor.example.com/callback')
  await page.getByRole('button', { name: 'Register' }).click()
  await expect(page.getByRole('heading', { name: 'Save the secret' })).toBeVisible()
  await page.getByRole('dialog').getByRole('button', { name: /saved/i }).click()
  await expect(page.getByRole('heading', { level: 1, name: 'Harbor' })).toBeVisible()
})

test('the command palette finds a person', async ({ page }) => {
  await page.goto('/ui/')
  await expect(page.getByRole('heading', { level: 1 })).toBeVisible()
  await page.keyboard.press('Control+k')
  await page.getByRole('combobox').fill('dmitri')
  await expect(page.getByRole('option', { name: /Dmitri Sato/ })).toBeVisible()
  await page.keyboard.press('Enter')
  await expect(page.getByRole('heading', { level: 1, name: 'Dmitri Sato' })).toBeVisible()
})

test('a viewer looks and changes nothing', async ({ page }) => {
  await page.goto('/ui/users?role=viewer')
  await expect(page.getByRole('row').nth(3)).toBeVisible()
  await expect(page.getByRole('button', { name: 'Invite' })).toHaveCount(0)
})

test('someone without a role gets their own account and nothing else', async ({ page }) => {
  await page.goto('/ui/?role=user')
  await expect(page).toHaveURL(/\/ui\/account/)
  await expect(page.getByRole('navigation', { name: 'Main' }).getByRole('link')).toHaveCount(1)
})

test('turning the second factor off shows at once', async ({ page }) => {
  await page.goto('/ui/account?tab=security')
  await page.getByRole('button', { name: 'Turn off' }).click()
  await page.getByLabel('Your password').fill('any password at all')
  await page.getByRole('dialog').getByRole('button', { name: 'Turn it off' }).click()
  await expect(page.getByRole('button', { name: 'Set it up' })).toBeVisible()
})

test('an administrator decides what an agent asked for', async ({ page }) => {
  await page.goto('/ui/agents')
  await expect(page.getByRole('link', { name: 'Agents 2 waiting' })).toBeVisible()
  const unlock = page.getByRole('group', { name: 'Unlock an account' })
  await expect(unlock.getByRole('link', { name: 'farid@example.com' })).toBeVisible()
  await unlock.getByRole('button', { name: 'Allow' }).click()
  await expect(unlock).toHaveCount(0)
  await page.getByRole('group', { name: 'Invite someone' }).getByRole('button', { name: 'Decline' }).click()
  await page.getByRole('dialog').getByLabel('Why').fill('Not a colleague')
  await page.getByRole('dialog').getByRole('button', { name: 'Decline' }).click()
  await expect(page.getByText('Nothing waits')).toBeVisible()
  await expect(page.getByRole('row', { name: /Invite someone.*Not a colleague/ })).toBeVisible()
})

test('a token for an agent is shown once, with what a client needs', async ({ page }) => {
  await page.goto('/ui/agents?tab=tokens')
  await page.getByRole('button', { name: 'Make a token' }).click()
  const dialog = page.getByRole('dialog')
  await dialog.getByLabel('Name').fill('Night shift')
  await dialog.getByLabel('Your password').fill('any password at all')
  await dialog.getByRole('button', { name: 'Make the token' }).click()
  await expect(page.getByRole('heading', { name: 'Save the token' })).toBeVisible()
  await expect(page.getByRole('dialog')).toContainText('https://id.example.com/mcp')
  await page.getByRole('dialog').getByRole('button', { name: /saved/i }).click()
  await page.getByRole('button', { name: 'Revoke Night shift' }).click()
  await page.getByRole('alertdialog').getByRole('button', { name: 'Revoke' }).click()
  await expect(page.getByRole('row', { name: /Night shift/ })).toHaveCount(0)
})

test('someone who may approve lets a colleague look at production, and ends it', async ({ page }) => {
  await page.goto('/ui/production-access')
  await expect(page.getByRole('link', { name: 'Production access 1 waiting' })).toBeVisible()
  const request = page.getByRole('group', { name: 'esther@example.com, ledger-production' })
  await expect(request).toContainText('Checkout answers 500 for some orders')
  await request.getByRole('button', { name: 'Approve' }).click()
  const dialog = page.getByRole('dialog')
  await dialog.getByLabel('Your password').fill('wrong')
  await dialog.getByRole('button', { name: 'Approve' }).click()
  await expect(dialog.getByRole('alert')).toContainText('The password is not right')
  await dialog.getByLabel('Your password').fill('any password at all')
  await dialog.getByRole('button', { name: 'Approve' }).click()
  await expect(request).toContainText('active')

  await request.getByRole('button', { name: 'End it now' }).click()
  await page.getByRole('alertdialog').getByRole('button', { name: 'End it' }).click()
  await expect(page.getByRole('row', { name: /esther@example.com.*Checkout.*revoked/ })).toBeVisible()
})

test('a super admin adds a deployment and says who approves', async ({ page }) => {
  await page.goto('/ui/production-access?tab=deployments')
  await page.getByRole('button', { name: 'Add a deployment' }).click()
  await page.getByRole('dialog').getByLabel('Name').fill('harbor-production')
  await page.getByRole('dialog').getByLabel('Address').fill('https://harbor.example.com')
  await page.getByRole('dialog').getByRole('button', { name: 'Save' }).click()
  const harbor = page.getByRole('group', { name: 'harbor-production' })
  await expect(harbor).toContainText('Nobody approves, so nobody can ask.')

  await harbor.getByRole('button', { name: 'People of harbor-production' }).click()
  const dialog = page.getByRole('dialog')
  await dialog.getByLabel('Email').fill('nobody@example.com')
  await dialog.getByRole('button', { name: 'Save' }).click()
  await expect(dialog.getByLabel('Email')).toHaveAccessibleDescription(/is no account here/)
  await dialog.getByLabel('Email').fill('bram@example.com')
  await dialog.getByRole('switch', { name: 'May approve what others ask' }).click()
  await dialog.getByRole('button', { name: 'Save' }).click()
  await expect(harbor).toContainText('bram@example.com asks and approves')
})

test('a viewer sees the deployments and changes none', async ({ page }) => {
  await page.goto('/ui/production-access?tab=deployments&role=viewer')
  await expect(page.getByRole('group', { name: 'ledger-production' })).toBeVisible()
  await expect(page.getByRole('button', { name: 'Add a deployment' })).toHaveCount(0)
})
