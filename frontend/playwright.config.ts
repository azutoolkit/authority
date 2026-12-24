import { defineConfig } from '@playwright/test'

const port = Number(process.env.E2E_PORT ?? 3100)

/** A running server to test the console on. Without one it runs with made-up data. */
const live = process.env.E2E_LIVE_URL

export default defineConfig({
  testDir: live ? './e2e/live' : './e2e/mock',
  timeout: 30_000,
  fullyParallel: true,
  forbidOnly: !!process.env.CI,
  reporter: [['list']],
  use: {
    baseURL: live ?? `http://127.0.0.1:${port}`,
    // Playwright's own Chromium (`pnpm exec playwright install chromium`) unless PLAYWRIGHT_CHROMIUM names another
    launchOptions: { executablePath: process.env.PLAYWRIGHT_CHROMIUM || undefined },
    screenshot: 'only-on-failure',
  },
  // Build it first: `NUXT_PUBLIC_MOCK_MODE=true pnpm generate`
  webServer: live ? undefined : { command: `PORT=${port} node e2e/serve.mjs`, url: `http://127.0.0.1:${port}/ui/`, reuseExistingServer: !process.env.CI },
})
