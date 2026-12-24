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
