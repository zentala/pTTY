/** "Use": the row under the window says what the screen on show does, connecting again is told step by step, and Ctrl+F4 cannot close the tab by surprise. */
import { expect, test, type Page } from '@playwright/test'
import { LINE } from './site'

const key = (page: Page, n: number) => page.locator(`[data-key='${n}']`)
const screen = (page: Page) => page.locator('.monitor .terminal:visible')
const life = (page: Page) => page.locator('[data-life]')
const state = (page: Page) => page.locator('[data-life-state]')
const caption = (page: Page) => page.locator('[data-caption]')
const chips = (page: Page) => page.locator('[data-life] [data-go]:visible')
const COMMAND = 'ssh -t server ptty'
const QUESTION = 'Would you like to run the following command?'
const ANSWERED = 'You approved codex to run npm run db:migrate'
/** Longer than any wait the page ever had before it answered by itself. */
const PATIENCE_MS = 10_000

/** Write down every state of the row and every caption, each change once. */
const watch = (page: Page) =>
  page.evaluate(() => {
    const player = document.querySelector<HTMLElement>('[data-player]')!
    const log: string[] = []
    const note = (entry: string) => log.at(-1) !== entry && !log.slice(-2).includes(entry) && log.push(entry)
    const look = () => {
      note(`state ${player.querySelector('[data-life-state]')!.textContent}`)
      note(`caption ${player.querySelector('[data-caption]')!.textContent}`)
    }
    new MutationObserver(look).observe(player, { subtree: true, childList: true, attributes: true, characterData: true })
    look()
    Object.assign(window, { useLog: log })
  })
const seen = (page: Page) => page.evaluate(() => (window as unknown as { useLog: string[] }).useLog)
/** Whether the browser would ask before it leaves the page now. */
const asksBeforeLeaving = (page: Page) => page.evaluate(() => !window.dispatchEvent(new Event('beforeunload', { cancelable: true })))

test.beforeEach(async ({ page }) => {
  await page.goto('/use/', { waitUntil: 'networkidle' })
})

test('"Connect again" is the first page again: the prompt, the command key by key, Connecting, Connected', async ({ page }) => {
  await page.locator('[data-cut]').click()
  await expect(state(page)).toHaveText(LINE.lost)
  await expect(screen(page)).toContainText('Broken pipe')
  await watch(page)
  await page.locator('[data-cut]').click()
  // The command is not there at once: it is typed.
  await expect(caption(page)).toHaveText('You type the same command again.')
  expect((await screen(page).innerText()).match(/ssh -t server ptty/g)).toHaveLength(1)
  await expect(page.locator('[data-cut]')).toHaveAttribute('aria-disabled', 'true')
  await expect(page.locator('[data-player]')).toHaveAttribute('data-line', 'dial')
  expect((await screen(page).innerText()).match(/ssh -t server ptty/g)).toHaveLength(2)
  await expect(page.locator('.monitor .terminal:visible .bar')).toBeHidden()
  await expect(state(page)).toHaveText(LINE.on, { timeout: 10_000 })
  await expect(page.locator('.monitor .terminal:visible .bar')).toBeVisible()
  await expect(page.locator('[data-cut] [data-show]:visible')).toHaveText('Cut the connection')
  await expect(state(page)).toHaveText('Playing')
  const log = await seen(page)
  const order = ['caption You type the same command again.', `state ${LINE.dial}`, `state ${LINE.on}`, 'state Playing'].map((entry) => log.lastIndexOf(entry))
  expect(order, log.join(' | ')).toEqual([...order].sort((a, b) => a - b))
  expect(Math.min(...order)).toBeGreaterThanOrEqual(0)
})

test('the command is typed key by key', async ({ page }) => {
  await page.locator('[data-cut]').click()
  await page.evaluate((command) => {
    const lengths = new Set<number>()
    const look = () => {
      const last = [...document.querySelectorAll<HTMLElement>('.monitor .terminal .screen')].find((part) => part.checkVisibility())!.innerText.split('\n').filter((line) => line.trim()).at(-1) ?? ''
      if (command.startsWith(last.split('$ ')[1] ?? '\0')) lengths.add(last.length)
    }
    new MutationObserver(look).observe(document.querySelector('[data-player]')!, { subtree: true, childList: true, characterData: true })
    Object.assign(window, { typedLengths: lengths })
  }, COMMAND)
  await page.locator('[data-cut]').click()
  await expect(state(page)).toHaveText(LINE.on, { timeout: 10_000 })
  const lengths = await page.evaluate(() => (window as unknown as { typedLengths: Set<number> }).typedLengths.size)
  // A space at the end of a line does not show in its text, so count the other keys.
  expect(lengths).toBeGreaterThanOrEqual(COMMAND.replace(/ /g, '').length - 1)
})

test('a click while the command is on its way changes nothing', async ({ page }) => {
  await page.locator('[data-cut]').click()
  await page.locator('[data-cut]').click()
  await page.locator('[data-cut]').click({ force: true })
  await page.locator('[data-cut]').click({ force: true })
  await expect(state(page)).toHaveText(LINE.on, { timeout: 10_000 })
  await expect(state(page)).toHaveText('Playing', { timeout: 10_000 })
})

test('on a quiet console the row says so and offers the busy ones, never "Playing"', async ({ page }) => {
  await expect(state(page)).toHaveText('Playing')
  await expect(life(page)).toHaveAttribute('data-offer', 'track')
  await key(page, 3).click()
  await expect(state(page)).toHaveText('Nothing runs in this console')
  await expect(chips(page)).toHaveText(['F1apt', 'F2codex', 'F4vite'])
  await expect(life(page).locator('.track')).toBeHidden()
  // Time still runs on the server: only this screen is still.
  await expect(life(page)).toHaveAttribute('data-running')
  await page.waitForTimeout(1500)
  await expect(state(page)).toHaveText('Nothing runs in this console')
  await chips(page).filter({ hasText: 'vite' }).click()
  await expect(key(page, 4)).toHaveAttribute('aria-pressed', 'true')
  await expect(state(page)).toHaveText('Playing')
  await expect(life(page)).toHaveAttribute('data-offer', 'track')
  await expect(chips(page)).toHaveCount(0)
})

test('the list and the help are still screens too', async ({ page }) => {
  for (const n of [11, 12]) {
    await key(page, n).click()
    await expect(state(page)).toHaveText('Nothing moves on this screen')
    await expect(chips(page).first()).toBeVisible()
    await page.keyboard.press('Escape')
    await expect(state(page)).toHaveText('Playing')
  }
})

test('the question of the agent stands until the visitor answers, and the row offers the key', async ({ page }) => {
  test.setTimeout(60_000)
  await key(page, 2).click()
  await expect(screen(page)).toContainText(QUESTION)
  await expect(state(page)).toHaveText('The agent waits for your answer')
  await expect(page.locator('[data-answer]')).toBeVisible()
  await expect(page.locator('[data-answer]')).toHaveText('Enteranswers yes')
  await page.waitForTimeout(PATIENCE_MS)
  await expect(screen(page)).toContainText(QUESTION)
  await expect(screen(page)).not.toContainText(ANSWERED)
  await expect(state(page)).toHaveText('The agent waits for your answer')
  await page.keyboard.press('Enter')
  await expect(screen(page)).toContainText(ANSWERED)
  await expect(page.locator('[data-answer]')).toBeHidden()
  await expect(state(page)).toHaveText('Playing')
  await expect(screen(page)).toContainText('3 migrations applied', { timeout: 10_000 })
})

for (const [way, answer] of [
  ['a click on the first answer', (page: Page) => screen(page).locator('[data-yes]').click()],
  ['the key the row offers', (page: Page) => page.locator('[data-answer]').click()],
] as const) {
  test(`${way} answers the agent`, async ({ page }) => {
    await key(page, 2).click()
    await expect(screen(page)).toContainText(QUESTION)
    await answer(page)
    await expect(screen(page)).toContainText(ANSWERED)
  })
}

test.describe('Ctrl+F4 closes a browser tab', () => {
  test('the page says so beside the terminal, and names the digit', async ({ page }) => {
    await expect(page.locator('.player .controls')).toContainText('Press 2, or click a key or a tab.')
    await expect(page.locator('.player .controls')).toContainText('Here a digit is safer: Ctrl+F4 closes a browser tab.')
    await expect(page.locator('[data-digits]')).toHaveCount(0)
  })

  test('after a Ctrl+F key the browser asks before it leaves, only while Ctrl is held', async ({ page }) => {
    expect(await asksBeforeLeaving(page)).toBe(false)
    await page.keyboard.down('Control')
    expect(await asksBeforeLeaving(page), 'Ctrl alone, before any Ctrl+F key').toBe(false)
    await page.keyboard.press('F2')
    await expect(key(page, 2)).toHaveAttribute('aria-pressed', 'true')
    expect(await asksBeforeLeaving(page), 'Ctrl held after Ctrl+F2').toBe(true)
    await page.keyboard.up('Control')
    expect(await asksBeforeLeaving(page), 'Ctrl let go').toBe(false)
    await page.keyboard.down('Control')
    expect(await asksBeforeLeaving(page), 'Ctrl held again').toBe(true)
    // Ctrl with another key, such as R for a reload, is the visitor's own wish to leave.
    await page.keyboard.down('a')
    expect(await asksBeforeLeaving(page), 'Ctrl with another key').toBe(false)
    await page.keyboard.up('a')
    await page.keyboard.up('Control')
    expect(await asksBeforeLeaving(page)).toBe(false)
  })

  test('digits, clicks and a window that loses the keyboard never make it ask', async ({ page }) => {
    await page.keyboard.press('4')
    await key(page, 3).click()
    expect(await asksBeforeLeaving(page)).toBe(false)
    await page.keyboard.down('Control')
    await page.keyboard.press('F2')
    expect(await asksBeforeLeaving(page), 'Ctrl held after Ctrl+F2').toBe(true)
    await page.evaluate(() => window.dispatchEvent(new Event('blur')))
    expect(await asksBeforeLeaving(page), 'the window lost the keyboard').toBe(false)
    await page.keyboard.up('Control')
  })

  test('a link leaves at once after a Ctrl+F key', async ({ page }) => {
    await page.keyboard.down('Control')
    await page.keyboard.press('F2')
    expect(await asksBeforeLeaving(page), 'Ctrl held after Ctrl+F2').toBe(true)
    await page.keyboard.up('Control')
    let asked = false
    page.on('dialog', (dialog) => {
      asked = true
      void dialog.accept()
    })
    await page.locator('a[href="/install/"]:visible').first().click()
    await expect(page).toHaveURL(/\/install\/$/)
    expect(asked).toBe(false)
  })
})
