/** The first page tells the state of the SSH line in words, leaves the agent's question to the visitor, and shows life on the server. */
import { expect, test, type Page } from '@playwright/test'
import { arrive, bar, demo, lineWord, openBeforeFilm, screen, step, tab } from './demo'
import { LINE } from './site'

const QUESTION = 'Would you like to run the following command?'
const ANSWERED = 'You approved codex to run npm run db:migrate'
/** The film of the first three steps, as the line tells it. */
const FILM = [LINE.none, LINE.dial, LINE.on, LINE.lost, LINE.dial, LINE.on]
/** The shortest time a state stands in the film: long enough to read its word. */
const LEAST_MS = { [LINE.dial]: 1200, [LINE.on]: 3000, [LINE.lost]: 3000 }
/** Longer than any wait the film ever had before it answered by itself. */
const PATIENCE_MS = 10_000
const SMALLEST_PX = 16
const slot = (page: Page, n: number) => page.locator(`[data-slot='${n}']`)
/** The film connects by itself; from then on the tabs of pTTY are there to click. */
const connected = async (page: Page) => {
  await page.goto('/', { waitUntil: 'networkidle' })
  await arrive(page)
  await expect(bar(page)).toBeVisible({ timeout: 10_000 })
}

/** Write down every word of the line with the moment it appeared. */
const watchLine = (page: Page) =>
  page.evaluate(() => {
    const word = document.querySelector('[data-demo] [data-line-word]')!
    const log: [string, number][] = []
    const look = () => log.at(-1)?.[0] !== word.textContent && log.push([word.textContent!, performance.now()])
    new MutationObserver(look).observe(word, { subtree: true, childList: true, characterData: true })
    look()
    Object.assign(window, { lineLog: log })
  })
const lineLog = (page: Page) => page.evaluate(() => (window as unknown as { lineLog: [string, number][] }).lineLog)

test.describe('the state of the line', () => {
  test('the film tells every state in order, and each stands long enough to read', async ({ page }) => {
    await openBeforeFilm(page, watchLine)
    await expect(lineWord(page)).toHaveText(LINE.on, { timeout: 10_000 })
    await expect(page.locator('.steps .say:visible')).toContainText('Connected. pTTY opens console 1')
    await expect(step(page, 4)).toHaveAttribute('aria-current', 'step', { timeout: 30_000 })
    const log = await lineLog(page)
    expect(log.map(([word]) => word)).toEqual(FILM)
    for (const [i, [word, since]] of log.slice(0, -1).entries()) {
      const stood = log[i + 1]![1] - since
      if (word in LEAST_MS) expect(stood, `${word} stood ${Math.round(stood)} ms`).toBeGreaterThanOrEqual(LEAST_MS[word as keyof typeof LEAST_MS])
    }
  })

  test('the word stands beside "Your computer", large, and agrees with the wire', async ({ page }) => {
    await page.emulateMedia({ reducedMotion: 'reduce' })
    await page.goto('/', { waitUntil: 'networkidle' })
    for (const [n, state] of [[1, 'on'], [2, 'lost'], [3, 'on']] as const) {
      await step(page, n).click()
      await expect(lineWord(page)).toHaveText(LINE[state])
      await expect(demo(page).locator('.wire .state:visible')).toHaveAttribute('data-when', state)
    }
    await expect(demo(page).locator('.laptop .place')).toContainText(LINE.on)
    const size = await lineWord(page).evaluate((word) => parseFloat(getComputedStyle(word).fontSize))
    expect(size).toBeGreaterThanOrEqual(SMALLEST_PX)
    await demo(page).locator('[data-close]:visible').click()
    await expect(lineWord(page)).toHaveText(LINE.none)
  })
})

test.describe('the question in console 2', () => {
  test.beforeEach(async ({ page }) => {
    await connected(page)
    await tab(page, 2).click()
    await expect(screen(page)).toContainText(QUESTION)
  })

  test('stands until the visitor answers, and the page offers the key', async ({ page }) => {
    test.setTimeout(60_000)
    const keys = page.locator('[data-own-keys]')
    await expect(page.locator('[data-free]')).toContainText('Enter, or a click on its first answer, says yes.')
    await expect(keys.locator("[data-own='enter']")).toBeVisible()
    await expect(keys.locator("[data-own='enter']")).toHaveAccessibleName('Enter: answer yes')
    await expect(keys.locator("[data-own='up']")).toBeHidden()
    // Enter in another console is not an answer.
    await tab(page, 3).click()
    await page.keyboard.press('Enter')
    await page.waitForTimeout(PATIENCE_MS)
    await tab(page, 2).click()
    await expect(screen(page)).toContainText(QUESTION)
    await expect(screen(page)).not.toContainText(ANSWERED)
    await expect(slot(page, 2)).not.toHaveAttribute('data-works')
    await page.keyboard.press('Enter')
    await expect(screen(page)).toContainText(ANSWERED)
    await expect(keys).toBeHidden()
    await expect(slot(page, 2)).toHaveAttribute('data-works')
  })

  for (const [way, answer] of [
    ['the key Y', (page: Page) => page.keyboard.press('y')],
    ['a click on the first answer', (page: Page) => screen(page).locator('[data-yes]').click()],
    ['the Enter key of the page', (page: Page) => page.locator("[data-own='enter']").click()],
  ] as const) {
    test(`${way} answers it`, async ({ page }) => {
      await expect(screen(page).locator('[data-yes]')).toHaveCount(1)
      await answer(page)
      await expect(screen(page)).toContainText(ANSWERED)
      await expect(screen(page).locator('[data-yes]')).toHaveCount(0)
    })
  }

})

test.describe('the server box', () => {
  test('says "waking up" while a console starts, then what runs there', async ({ page }) => {
    await connected(page)
    const name = slot(page, 5).locator('[data-name]')
    await expect(name).toHaveText('asleep')
    await tab(page, 5).click()
    await expect(name).toHaveText('waking up')
    await expect(slot(page, 5)).toHaveAttribute('data-state', 'waking')
    await expect(name).toHaveText('bash')
    // The one you are in is blue here, as its tab is.
    await expect(slot(page, 5)).toHaveAttribute('data-state', 'here')
  })

  test('a busy console shows its own sign of life, and none of them moves for a visitor who asked for less motion', async ({ page }) => {
    await page.goto('/', { waitUntil: 'networkidle' })
    // The dev server answers requests: its row works. The agent only waits: its row does not.
    await expect(slot(page, 4)).toHaveAttribute('data-works')
    await expect(slot(page, 4).locator('.blip')).toBeVisible()
    await expect(slot(page, 2)).not.toHaveAttribute('data-works')
    await expect(slot(page, 3)).not.toHaveAttribute('data-works')
    await page.emulateMedia({ reducedMotion: 'reduce' })
    await page.reload({ waitUntil: 'networkidle' })
    await tab(page, 2).click()
    await page.keyboard.press('Enter')
    await expect(slot(page, 2)).toHaveAttribute('data-works')
    const moving = await page.locator('.server').evaluate((box) => box.getAnimations({ subtree: true }).filter((motion) => motion.playState === 'running').length)
    expect(moving).toBe(0)
  })
})
