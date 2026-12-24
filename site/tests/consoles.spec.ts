/** The working row on the page "Use": every way to switch, and the browser keys left alone. */
import { expect, test, type Page } from '@playwright/test'

const key = (page: Page, n: number) => page.locator(`[data-key='${n}']`)
const tab = (page: Page, n: number) => page.locator(`.monitor [data-tab='${n}']:visible`)
const screen = (page: Page) => page.locator('.monitor .terminal:visible')
/** Long enough for a few steps of the meter. */
const CUT_MS = 5000
/** "Connect again" types the command and waits for ssh: about four seconds. */
const REDIAL_MS = 10_000
const packagesDone = async (page: Page) => Number(/(\d+) of 480/.exec(await screen(page).innerText())?.[1])
const isOpen = (page: Page, n: number) => expect(key(page, n)).toHaveAttribute('aria-pressed', 'true')

test.beforeEach(async ({ page }) => {
  await page.goto('/use/', { waitUntil: 'networkidle' })
})

test('a digit opens a console, 0 opens the tenth', async ({ page }) => {
  await page.keyboard.press('4')
  await isOpen(page, 4)
  await expect(screen(page)).toContainText('GET /settings')
  await expect(tab(page, 4)).toHaveAttribute('data-state', 'here')
  await page.keyboard.press('0')
  await isOpen(page, 10)
})

test('a click opens a console, on a key and on a tab', async ({ page }) => {
  await key(page, 2).click()
  await isOpen(page, 2)
  await expect(key(page, 2)).toHaveAttribute('data-state', 'here')
  await tab(page, 3).click()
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

test('Ctrl+F2 works as on the server, and Ctrl goes down with the key', async ({ page, viewport }) => {
  await page.keyboard.down('Control')
  await page.keyboard.down('F2')
  await expect(key(page, 2)).toHaveClass(/down/)
  if (viewport!.width > 1000) await expect(page.locator('[data-ctrl]')).toHaveClass(/down/)
  await page.keyboard.up('F2')
  await page.keyboard.up('Control')
  await isOpen(page, 2)
  await expect(key(page, 2)).not.toHaveClass(/down/)
})

test('Ctrl+F11 and Ctrl+F12 open the list and the help here too', async ({ page }) => {
  await page.keyboard.press('Control+F11')
  await isOpen(page, 11)
  await expect(screen(page)).toContainText('Consoles')
  await page.keyboard.press('Control+F12')
  await isOpen(page, 12)
  await expect(screen(page)).toContainText('Help')
})

for (const [n, text] of [
  [11, 'Consoles'],
  [12, 'Help'],
] as const) {
  test(`F${n} is lit while its window is open, and the console is lit again after`, async ({ page }) => {
    await page.keyboard.press('4')
    await key(page, n).click()
    await expect(screen(page)).toContainText(text)
    await expect(key(page, n)).toHaveAttribute('data-state', 'here')
    await expect(tab(page, n)).toHaveAttribute('data-state', 'here')
    await expect(key(page, 4)).toHaveAttribute('data-state', 'running')
    await expect(key(page, 4)).toHaveAttribute('aria-pressed', 'false')
    await expect(tab(page, 4)).toHaveAttribute('data-state', 'under')
    await page.keyboard.press('Escape')
    await expect(key(page, 4)).toHaveAttribute('data-state', 'here')
    await expect(tab(page, 4)).toHaveAttribute('data-state', 'here')
    await expect(key(page, n)).not.toHaveAttribute('data-state')
    await expect(tab(page, n)).toHaveAttribute('data-state', 'tool')
  })
}

test('a sleeping console starts when you go to it', async ({ page }) => {
  await expect(tab(page, 9)).toHaveAttribute('data-state', 'asleep')
  await page.keyboard.press('9')
  await expect(tab(page, 9)).toHaveAttribute('data-state', 'waking')
  expect((await screen(page).locator('.row').allInnerTexts()).join('').trim()).toBe('')
  await expect(tab(page, 9)).toHaveAttribute('data-state', 'here')
  await expect(screen(page)).toContainText('$')
  await page.keyboard.press('1')
  await expect(tab(page, 9)).toHaveAttribute('data-state', 'idle')
})

test('keys that belong to the browser stay with the browser', async ({ page }) => {
  const taken = await page.evaluate(() => {
    const chords: KeyboardEventInit[] = [
      ...['F1', 'F5', 'F6', 'F11', 'F12', 'Tab', 'r'].map((name) => ({ key: name })),
      ...['F4', 'F5', '1', 'r', 'l'].map((name) => ({ key: name, ctrlKey: true })),
      { key: 'I', ctrlKey: true, shiftKey: true },
      { key: '1', altKey: true },
    ]
    return chords.filter((init) => !document.body.dispatchEvent(new KeyboardEvent('keydown', { ...init, bubbles: true, cancelable: true })))
  })
  expect(taken).toEqual([])
})

test('the work goes on while the line is cut, and the button says what it will do', async ({ page }) => {
  await key(page, 1).click()
  const before = await packagesDone(page)
  await expect(page.locator('[data-cut] [data-show]:visible')).toHaveText('Cut the connection')
  await page.locator('[data-cut]').click()
  await expect(page.locator('[data-cut] [data-show]:visible')).toHaveText('Connect again')
  await expect(screen(page)).toContainText('Broken pipe')
  await expect(key(page, 2)).toHaveAttribute('aria-disabled', 'true')
  await page.waitForTimeout(CUT_MS)
  await page.locator('[data-cut]').click()
  await expect(page.locator('[data-caption]')).toHaveText('Connected. The upgrade never stopped.', { timeout: REDIAL_MS })
  // Read once, at the moment the screen is back: a later read would also pass when the work only resumed now.
  const after = await packagesDone(page)
  // The meter does about three packages a second: work that only resumed now would show far fewer.
  expect(after).toBeGreaterThan(before + 10)
})

test('connecting again opens the console you used last', async ({ page }) => {
  await key(page, 3).click()
  await page.locator('[data-cut]').click()
  await page.locator('[data-cut]').click()
  await expect(key(page, 3)).toHaveAttribute('aria-pressed', 'true', { timeout: REDIAL_MS })
})

/** Every word a visitor can read in the player. */
const seen = (page: Page) => page.locator('[data-player]').innerText()
/** Longer than a second of the recording, so its clock must have moved. */
const WATCH_MS = 1600

for (const n of [1, 10]) {
  for (const line of ['connected', 'cut'] as const) {
    test(`Pause and Play change what you see on console ${n}, line ${line}`, async ({ page }) => {
      await key(page, n).click()
      await expect(tab(page, n)).toHaveAttribute('data-state', 'here')
      if (line === 'cut') {
        await page.locator('[data-cut]').click()
        await expect(screen(page)).toContainText('Broken pipe')
      }
      await page.locator('[data-pause]').click()
      await expect(page.locator('[data-pause] [data-show]:visible')).toHaveText('Play')
      const paused = await seen(page)
      await page.waitForTimeout(WATCH_MS)
      expect(await seen(page)).toBe(paused)
      await page.locator('[data-pause]').click()
      await expect.poll(() => seen(page), { timeout: WATCH_MS * 2 }).not.toBe(paused.replace('Play', 'Pause'))
    })
  }
}

test('the recording shows its state, its clock and how far it is', async ({ page }) => {
  const life = page.locator('[data-life]')
  const clock = () => life.locator('[data-life-clock]').innerText()
  const filled = () => life.locator('[data-life-bar]').evaluate((bar) => bar.getBoundingClientRect().width)
  await expect(life.locator('[data-life-state]')).toHaveText('Playing')
  const [time, width] = [await clock(), await filled()]
  await expect.poll(clock).not.toBe(time)
  await expect.poll(filled).toBeGreaterThan(width)
  await page.locator('[data-pause]').click()
  await expect(life.locator('[data-life-state]')).toHaveText('Paused')
  const stopped = await clock()
  await page.waitForTimeout(WATCH_MS)
  expect(await clock()).toBe(stopped)
  await page.locator('[data-cut]').click()
  await expect(life.locator('[data-life-state]')).toHaveText('Connection lost, paused')
  await page.locator('[data-pause]').click()
  await expect(life.locator('[data-life-state]')).toHaveText('Connection lost')
  await expect.poll(clock).not.toBe(stopped)
})

test.describe('copying', () => {
  test.beforeEach(async ({ page, context }) => {
    await context.grantPermissions(['clipboard-read', 'clipboard-write'])
    await page.goto('/install/')
  })

  test('the copy button copies the command', async ({ page }) => {
    const button = page.locator('[data-copy]').first()
    await button.click()
    await expect(button).toHaveText('Copied')
    expect(await page.evaluate(() => navigator.clipboard.readText())).toBe(await button.getAttribute('data-copy'))
    expect(await button.getAttribute('data-copy')).toContain('install.sh | bash')
    await expect(button).toHaveText('Copy')
  })

  test('the copy button also works on a page without https', async ({ page }) => {
    const read = await page.evaluateHandle(() => navigator.clipboard)
    await page.evaluate(() => Object.defineProperty(navigator, 'clipboard', { value: undefined }))
    const button = page.locator('[data-copy="ssh -t server ptty"]')
    await button.click()
    await expect(button).toHaveText('Copied')
    await expect.poll(() => read.evaluate((clipboard) => clipboard.readText())).toBe('ssh -t server ptty')
  })

  test('the skill card copies one line for the agent', async ({ page }) => {
    await page.goto('/agents/')
    await expect(page.locator('#skill')).toContainText('SKILL.md')
    await expect(page.locator('#skill [data-copy]')).toHaveCount(1)
    await page.locator('#skill [data-copy]').click()
    expect(await page.evaluate(() => navigator.clipboard.readText())).toMatch(/^Read https:\/\/raw\.githubusercontent\.com\/zentala\/pTTY\/main\/skills\/ptty\/SKILL\.md and save it/)
  })
})

test('"Again" opens the page as it was: the first console and its sentence', async ({ page }) => {
  await page.clock.install()
  await page.goto('/use/', { waitUntil: 'networkidle' })
  const caption = page.locator('[data-caption]')
  const opening = await caption.innerText()
  await page.locator('[data-cut]').click()
  await expect(caption).toContainText('The connection is gone.')
  await page.clock.fastForward('03:00')
  await expect(page.locator('[data-life-state]')).toHaveText('The recording is over')
  await page.locator('[data-pause]').click()
  await expect(caption).toHaveText(opening)
  await expect(page.locator('[data-life-state]')).toHaveText('Playing')
})
