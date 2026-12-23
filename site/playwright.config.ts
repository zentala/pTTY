import { defineConfig } from '@playwright/test'

const PORT = 4352
const SIZES = { phone: { width: 390, height: 844 }, desktop: { width: 1280, height: 800 } }
const THEMES = ['light', 'dark'] as const

/** Every test runs at both widths in both themes, against the built page. */
export default defineConfig({
  testDir: 'tests',
  forbidOnly: !!process.env.CI,
  reporter: 'list',
  workers: 4,
  use: { baseURL: `http://127.0.0.1:${PORT}`, channel: 'chrome' },
  projects: Object.entries(SIZES).flatMap(([size, viewport]) =>
    THEMES.map((colorScheme) => ({ name: `${size}-${colorScheme}`, use: { viewport, colorScheme } })),
  ),
  webServer: {
    command: `npx astro preview --ignore-lock --host 127.0.0.1 --port ${PORT}`,
    port: PORT,
    reuseExistingServer: false,
  },
})
