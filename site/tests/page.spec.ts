/** The page as a document: clean, self-contained, readable, light. */
import { existsSync } from 'node:fs'
import { fileURLToPath } from 'node:url'
import AxeBuilder from '@axe-core/playwright'
import { expect, test, type Page } from '@playwright/test'

const REPO_ROOT = fileURLToPath(new URL('../..', import.meta.url))
const MAX_BYTES = 1_000_000
const RECORDING = /\/screens-\d+\.json$/
const TOUR_MS = 20_000

const overflow = (page: Page) => page.evaluate(() => document.documentElement.scrollWidth - document.documentElement.clientWidth)

test('loads clean, asks no other host and fits the width', async ({ page, baseURL }) => {
  const problems: string[] = []
  let bytes = 0
  page.on('console', (message) => problems.push(`console ${message.type()}: ${message.text()}`))
  page.on('pageerror', (error) => problems.push(`error: ${error.message}`))
  page.on('requestfailed', (request) => problems.push(`failed: ${request.url()}`))
  page.on('response', async (response) => {
    if (response.status() >= 400) problems.push(`${response.status()}: ${response.url()}`)
    if (!response.url().startsWith(baseURL!)) problems.push(`foreign: ${response.url()}`)
    if (!RECORDING.test(response.url())) bytes += (await response.body()).length
  })
  await page.goto('/', { waitUntil: 'networkidle' })
  expect(await overflow(page)).toBeLessThanOrEqual(0)
  expect(problems).toEqual([])
  expect(bytes).toBeGreaterThan(0)
  expect(bytes).toBeLessThan(MAX_BYTES)
  expect(await page.context().cookies()).toEqual([])
})

test('every link has a target', async ({ page }) => {
  await page.goto('/')
  const links = await page.locator('a').evaluateAll((all) => all.map((a) => a.getAttribute('href')!))
  for (const link of links.filter((href) => href.startsWith('#'))) await expect(page.locator(link)).toHaveCount(1)
  const files = links.map((href) => /\/blob\/main\/([^#]+)/.exec(href)?.[1]).filter((path) => path !== undefined)
  expect(files.length).toBeGreaterThan(0)
  expect(files.filter((path) => !existsSync(REPO_ROOT + path))).toEqual([])
})

test('has no accessibility violations', async ({ page }) => {
  await page.emulateMedia({ reducedMotion: 'reduce' })
  await page.goto('/', { waitUntil: 'networkidle' })
  const { violations } = await new AxeBuilder({ page }).analyze()
  expect(violations.map((v) => `${v.id}: ${v.nodes.map((n) => n.target).join(' | ')}`)).toEqual([])
})

test('stands still when the visitor asks for less motion', async ({ page }) => {
  await page.emulateMedia({ reducedMotion: 'reduce' })
  await page.clock.install()
  await page.goto('/', { waitUntil: 'networkidle' })
  const screen = page.locator('.monitor .terminal:visible')
  const before = await screen.innerText()
  await page.clock.runFor(TOUR_MS)
  expect(await screen.innerText()).toBe(before)
})

test('controls that share a row share a height', async ({ page }) => {
  await page.goto('/')
  const heights = (selector: string) =>
    page.locator(selector).evaluateAll((all) => new Set(all.map((e) => Math.round(e.getBoundingClientRect().height))).size)
  expect(await heights('.controls button')).toBe(1)
  expect(await heights('.keys button:nth-of-type(-n + 4)')).toBe(1)
})

test.describe('without JavaScript', () => {
  test.use({ javaScriptEnabled: false })

  test('shows the screen, the commands and every section', async ({ page }) => {
    await page.goto('/')
    await expect(page.locator('.monitor .terminal:visible')).toContainText('Moving 60 files')
    await expect(page.locator('.command').first()).toContainText('install.sh | bash')
    for (const heading of await page.locator('h2').all()) await expect(heading).toBeVisible()
    await expect(page.locator('[data-copy]:visible, [data-cut]:visible')).toHaveCount(0)
    await expect(page.getByText('The keys above need JavaScript.')).toBeVisible()
  })
})
