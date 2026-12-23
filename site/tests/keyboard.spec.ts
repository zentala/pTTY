/** When a key belongs to the page, and what a screen reader hears. */
import { expect, test, type Page } from '@playwright/test'

const key = (page: Page, n: number) => page.locator(`[data-key='${n}']`)
const screen = (page: Page) => page.locator('.monitor .terminal:visible')
const isOpen = (page: Page, n: number) => expect(key(page, n)).toHaveAttribute('aria-pressed', 'true')
const CONSOLES = Array.from({ length: 10 }, (_, i) => i + 1)
/** What the list writes for a state of the bar. `here` is whatever runs there. */
const IN_LIST: Record<string, RegExp> = {
  'needs-you': /needs you/,
  asleep: /asleep/,
  idle: /idle/,
  running: /claude|codex|vite|less/,
  here: /idle|claude|codex|vite|less/,
}

test.beforeEach(async ({ page }) => {
  await page.goto('/', { waitUntil: 'networkidle' })
})

test('digits do nothing while the terminal is off the screen', async ({ page }) => {
  await page.keyboard.press('3')
  await page.locator('#install').scrollIntoViewIfNeeded()
  await page.evaluate(() => document.querySelector('#install')!.scrollIntoView({ behavior: 'instant' }))
  await page.keyboard.press('7')
  await page.keyboard.press('Control+F8')
  await isOpen(page, 3)
})

test('digits typed into a field stay in the field', async ({ page }) => {
  await page.keyboard.press('3')
  // The page has no text field; a browser extension may add one.
  await page.evaluate(() => {
    const field = document.createElement('input')
    field.id = 'field'
    document.querySelector('.hero')!.prepend(field)
    field.focus({ preventScroll: true })
  })
  await page.keyboard.press('7')
  await expect(page.locator('#field')).toHaveValue('7')
  await isOpen(page, 3)
})

for (const [n, text] of [
  [11, 'Consoles'],
  [12, 'Help'],
] as const) {
  test(`Escape closes the F${n} view`, async ({ page }) => {
    await page.keyboard.press('4')
    await key(page, n).click()
    await expect(screen(page)).toContainText(text)
    await page.keyboard.press('Escape')
    await isOpen(page, 4)
    await expect(screen(page)).toContainText('GET /settings')
  })
}

test('the list of F11 agrees with the tabs', async ({ page }) => {
  for (const digit of ['', '2', '9', '3']) {
    if (digit) await page.keyboard.press(digit)
    await key(page, 11).click()
    await expect(screen(page)).toContainText('find >')
    const lines = (await screen(page).innerText()).split('\n')
    for (const n of CONSOLES) {
      const state = await page.locator(`.monitor [data-tab='${n}']:visible`).getAttribute('data-state')
      const line = lines.find((text) => new RegExp(`\\bF${n}\\b.*(now|asleep)`).test(text))
      expect(line, `F${n} after "${digit}"`).toMatch(IN_LIST[state!]!)
    }
  }
})

test('a key pressed without a connection is announced', async ({ page }) => {
  await page.locator('[data-cut]').click()
  await page.keyboard.press('4')
  await expect(page.locator('[data-say]')).toContainText('console 4')
  await page.keyboard.press('5')
  await expect(page.locator('[data-say]')).toContainText('console 5')
})

test('a paused page does not claim that the agent went on', async ({ page }) => {
  await page.locator('[data-pause]').click()
  await page.locator('[data-cut]').click()
  await page.locator('[data-cut]').click()
  await expect(page.locator('[data-caption]')).toHaveText('Connected. Playback is paused, so nothing moved.')
  await expect(page.locator('[data-say]')).not.toContainText('never stopped')
})

test.describe('on a touch screen', () => {
  test.use({ hasTouch: true, isMobile: true })

  test('the switch for the digits is there', async ({ page }) => {
    await expect(page.locator('[data-digits]')).toBeVisible()
  })
})
