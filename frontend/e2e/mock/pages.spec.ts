import AxeBuilder from '@axe-core/playwright'
import { expect, test } from '@playwright/test'

// The mock driver counts its records from one: the first is the person signed in
const USER = '01MOCK00000000000000000005'
const PAGES = {
  Overview: '/', Users: '/users', Applications: '/clients', 'Register an application': '/clients/new', Scopes: '/scopes',
  Sessions: '/sessions', Permissions: '/consents', 'Audit log': '/audit', Settings: '/settings', Agents: '/agents', 'Production access': '/production-access', 'Your account': '/account?tab=security',
  'Esther Quispe': `/users/${USER}`,
}
const SCREENS = [
  { name: 'dark', theme: 'dark', viewport: { width: 1360, height: 900 } },
  { name: 'light', theme: 'light', viewport: { width: 1360, height: 900 } },
  { name: 'phone', theme: 'dark', viewport: { width: 360, height: 780 } },
]

for (const { name, theme, viewport } of SCREENS) {
  test.describe(name, () => {
    test.use({ viewport, reducedMotion: 'reduce' })
    test.beforeEach(({ page }) => page.addInitScript((value) => localStorage.setItem('authority.theme', value), theme))

    for (const [title, path] of Object.entries(PAGES)) {
      test(`${title} is accessible, fits and logs nothing`, async ({ page }) => {
        const logged: string[] = []
        page.on('console', (message) => ['error', 'warning'].includes(message.type()) && logged.push(message.text()))
        page.on('pageerror', (error) => logged.push(error.message))
        await page.goto(`/ui${path}`)
        await expect(page.getByRole('heading', { level: 1, name: title })).toBeVisible()
        await expect(page.locator('[data-slot=skeleton]')).toHaveCount(0)

        expect((await new AxeBuilder({ page }).analyze()).violations).toEqual([])
        expect(await page.evaluate(() => document.documentElement.scrollWidth - window.innerWidth)).toBeLessThanOrEqual(0)
        expect(logged).toEqual([])
      })
    }
  })
}
