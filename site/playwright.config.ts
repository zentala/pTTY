import { defineConfig } from '@playwright/test'

/** Two halves of the suite can run side by side: `PORT=4362 npx playwright test --shard=2/2 --output=test-results-2`. */
const PORT = Number(process.env.PORT ?? 4352)
const SIZES = { phone: { width: 390, height: 844 }, desktop: { width: 1280, height: 800 } }
const THEMES = ['light', 'dark'] as const

/** Every test runs at both widths in both themes, against the built page. */
export default defineConfig({
  testDir: 'tests',
  forbidOnly: !!process.env.CI,
  reporter: 'list',
  workers: 4,
  // Twice the usual limits: on a busy computer four pages at once took more than 30 seconds.
  timeout: 60_000,
  // With twelve browsers at once a page can stand still for some seconds before it answers a click.
  expect: { timeout: 10_000 },
  use: { baseURL: `http://127.0.0.1:${PORT}`, channel: 'chrome' },
  projects: Object.entries(SIZES).flatMap(([size, viewport]) =>
    THEMES.map((colorScheme) => ({ name: `${size}-${colorScheme}`, use: { viewport, colorScheme } })),
  ),
  webServer: {
    command: `npx astro preview --ignore-lock --host 127.0.0.1 --port ${PORT}`,
    port: PORT,
    reuseExistingServer: false,
    timeout: 120_000,
  },
})
