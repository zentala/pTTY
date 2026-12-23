/** The working row: every way to switch, and the browser keys left alone. */
import { expect, test, type Page } from '@playwright/test'

const key = (page: Page, n: number) => page.locator(`[data-key='${n}']`)
const screen = (page: Page) => page.locator('.monitor .terminal:visible')
/** Long enough for three files. */
const CUT_MS = 5000
const filesDone = async (page: Page) => Number(/(\d+) of 60 files/.exec(await screen(page).innerText())?.[1])
const isOpen = (page: Page, n: number) => expect(key(page, n)).toHaveAttribute('aria-pressed', 'true')

test.beforeEach(async ({ page }) => {
  await page.goto('/', { waitUntil: 'networkidle' })
})

test('a digit opens a console, 0 opens the tenth', async ({ page }) => {
  await page.keyboard.press('4')
  await isOpen(page, 4)
  await expect(screen(page)).toContainText('GET /settings')
  await expect(page.locator('.monitor [data-tab="4"]:visible')).toHaveAttribute('data-state', 'here')
  await page.keyboard.press('0')
  await isOpen(page, 10)
})

test('a click opens a console, on a key and on a tab', async ({ page }) => {
  await key(page, 2).click()
  await isOpen(page, 2)
  await expect(key(page, 2)).toHaveAttribute('data-state', 'here')
  await page.locator('.monitor [data-tab="3"]:visible').click()
  await isOpen(page, 3)
  await expect(key(page, 2)).toHaveAttribute('data-state', 'running')
})

test('Tab and Enter open a console and the tools', async ({ page }) => {
  await key(page, 2).focus()
  await page.keyboard.press('Tab')
  await expect(key(page, 3)).toBeFocused()
  await page.keyboard.press('Enter')
  await isOpen(page, 3)
  await key(page, 11).focus()
  await page.keyboard.press('Enter')
  await isOpen(page, 11)
  await expect(screen(page)).toContainText('Consoles')
})

test('Ctrl+F2 works as on the server', async ({ page }) => {
  await page.keyboard.press('Control+F2')
  await isOpen(page, 2)
})

test('keys that belong to the browser stay with the browser', async ({ page }) => {
  const taken = await page.evaluate(() => {
    const chords: KeyboardEventInit[] = [
      ...['F1', 'F5', 'F6', 'F11', 'F12', 'Tab', 'r'].map((name) => ({ key: name })),
      ...['F4', 'F5', 'F11', 'F12', '1', 'r', 'l'].map((name) => ({ key: name, ctrlKey: true })),
      { key: 'I', ctrlKey: true, shiftKey: true },
      { key: '1', altKey: true },
    ]
    return chords.filter((init) => !document.body.dispatchEvent(new KeyboardEvent('keydown', { ...init, bubbles: true, cancelable: true })))
  })
  expect(taken).toEqual([])
})

test('digits can be switched off', async ({ page }) => {
  await page.keyboard.press('3')
  await page.locator('[data-digits]').uncheck()
  await page.keyboard.press('7')
  await isOpen(page, 3)
})

test('the work goes on while the line is cut', async ({ page }) => {
  await key(page, 1).click()
  const before = await filesDone(page)
  await page.locator('[data-cut]').click()
  await expect(screen(page)).toContainText('Broken pipe')
  await expect(key(page, 2)).toHaveAttribute('aria-disabled', 'true')
  await page.waitForTimeout(CUT_MS)
  await page.locator('[data-cut]').click()
  // Read once: a later read would also pass when the work only resumed now.
  const after = await filesDone(page)
  // One file could fall into the moments around the cut, so ask for more.
  expect(after).toBeGreaterThan(before + 1)
  await expect(page.locator('[data-caption]')).toHaveText('Connected. The agent never stopped.')
})

test('the tour ends with every key ready', async ({ page }) => {
  await expect(page.locator('[data-caption]')).toContainText('Your turn', { timeout: 25_000 })
  await isOpen(page, 1)
})

test('the copy button copies the command', async ({ page, context }) => {
  await context.grantPermissions(['clipboard-read', 'clipboard-write'])
  const button = page.locator('[data-copy]').first()
  await button.click()
  await expect(button).toHaveText('Copied')
  expect(await page.evaluate(() => navigator.clipboard.readText())).toBe(await button.getAttribute('data-copy'))
  await expect(button).toHaveText('Copy')
})

test('the copy button also works on a page without https', async ({ page, context }) => {
  await context.grantPermissions(['clipboard-read', 'clipboard-write'])
  const read = await page.evaluateHandle(() => navigator.clipboard)
  await page.evaluate(() => Object.defineProperty(navigator, 'clipboard', { value: undefined }))
  const button = page.locator('[data-copy]').nth(2)
  await button.click()
  await expect(button).toHaveText('Copied')
  await expect.poll(() => read.evaluate((clipboard) => clipboard.readText())).toContain('RemoteCommand tmux')
})
