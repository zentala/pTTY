/** The guided demo of the first page: a terminal window, a connection and a server, and every way to drive it. */
import { expect, test, type Page } from '@playwright/test'

const STEP_NAMES = ['Connect', 'SSH drops', 'Come back', 'Switch', 'Wake']
/** Five steps of 4.8 seconds each, and a margin. */
const RUN_MS = 32_000
const TABS = Array.from({ length: 12 }, (_, i) => i + 1)

const demo = (page: Page) => page.locator('[data-demo]')
const terminalWindow = (page: Page) => page.locator('[data-demo] .window:visible')
const screen = (page: Page) => terminalWindow(page).locator('.screen')
const bar = (page: Page) => terminalWindow(page).locator('.bar')
const tab = (page: Page, n: number) => terminalWindow(page).locator(`[data-tab='${n}']`)
const step = (page: Page, n: number) => page.locator(`[data-step='${n - 1}']`)
const current = (page: Page, n: number) => expect(step(page, n)).toHaveAttribute('aria-current', 'step')
const count = async (page: Page) => Number(await page.locator('[data-count]').innerText())
const squeeze = (text: string) => text.replace(/\s+/g, ' ').trim()

test.describe('the demo', () => {
  test.beforeEach(async ({ page }) => {
    await page.emulateMedia({ reducedMotion: 'reduce' })
    await page.goto('/', { waitUntil: 'networkidle' })
  })

  test('has five steps that look like controls, each with its keys or its command', async ({ page }) => {
    await expect(page.locator('[data-step] .name')).toHaveText(STEP_NAMES)
    await expect(step(page, 4).locator('xpath=..').locator('.key')).toHaveText(['Ctrl', 'F2'])
    await expect(step(page, 5).locator('xpath=..').locator('.key')).toHaveText(['Ctrl', 'F5'])
    await expect(step(page, 1).locator('xpath=..').locator('code')).toHaveText('ssh -t server ptty')
    await expect(page.locator('.steps .say:visible')).toHaveCount(1)
    for (const n of [1, 2, 3, 4, 5]) {
      const look = await step(page, n).evaluate((button) => ({
        tag: button.tagName,
        cursor: getComputedStyle(button).cursor,
        numberBorder: parseFloat(getComputedStyle(button.querySelector('.n')!).borderTopWidth),
      }))
      expect(look).toEqual({ tag: 'BUTTON', cursor: 'pointer', numberBorder: 1 })
    }
  })

  test('every tab of the terminal is a button with a name, and opens what it names', async ({ page }) => {
    for (const n of TABS) {
      expect(await tab(page, n).evaluate((element) => element.tagName)).toBe('BUTTON')
      await expect(tab(page, n)).toHaveAccessibleName(n > 10 ? /Menu|Help/ : new RegExp(`Console ${n}$`))
    }
    await tab(page, 4).click()
    await expect(tab(page, 4)).toHaveAttribute('data-state', 'here')
    await expect(screen(page)).toContainText('GET /')
    await tab(page, 11).click()
    await expect(screen(page)).toContainText('pTTY · Consoles')
    await expect(tab(page, 11)).toHaveAttribute('data-state', 'here')
    await tab(page, 12).click()
    await expect(screen(page)).toContainText('pTTY · Help')
    await tab(page, 7).click()
    await expect(tab(page, 7)).toHaveAttribute('data-state', 'here')
    await expect(page.locator('[data-free]')).toHaveText('Console 7: it was asleep, and you started it.')
  })

  test('Escape closes the menu and the help, as their sentence says', async ({ page }) => {
    await tab(page, 3).click()
    for (const n of [11, 12]) {
      await tab(page, n).click()
      await expect(page.locator('[data-free]')).toContainText('Escape closes it.')
      await page.keyboard.press('Escape')
      await expect(tab(page, n)).toHaveAttribute('data-state', 'tool')
      await expect(tab(page, 3)).toHaveAttribute('data-state', 'here')
      await expect(page.locator('[data-free]')).toContainText('Console 3')
    }
  })

  test('Back and Next walk the steps, and so do the arrow keys', async ({ page }) => {
    await expect(page.locator('[data-prev]')).toBeDisabled()
    await page.locator('[data-next]').click()
    await current(page, 2)
    await expect(step(page, 1)).toHaveAttribute('data-done', '')
    await page.locator('[data-prev]').click()
    await current(page, 1)
    await step(page, 3).focus()
    await page.keyboard.press('ArrowRight')
    await current(page, 2)
    await page.keyboard.press('ArrowRight')
    await page.keyboard.press('ArrowRight')
    await page.keyboard.press('ArrowRight')
    await current(page, 5)
    await expect(page.locator('[data-next]')).toBeDisabled()
    await page.keyboard.press('ArrowLeft')
    await current(page, 4)
  })

  test('the status bar is inside the window, at its bottom, over the full width', async ({ page }) => {
    await expect(terminalWindow(page).locator('.titlebar')).toContainText('ssh -t server ptty')
    const [frame, status, text] = await Promise.all([terminalWindow(page).boundingBox(), bar(page).boundingBox(), screen(page).boundingBox()])
    expect(status!.x).toBeGreaterThanOrEqual(frame!.x)
    expect(status!.x + status!.width).toBeLessThanOrEqual(frame!.x + frame!.width)
    expect(frame!.width - status!.width).toBeLessThanOrEqual(6)
    expect(frame!.y + frame!.height - (status!.y + status!.height)).toBeLessThanOrEqual(4)
    expect(Math.abs(status!.y - (text!.y + text!.height))).toBeLessThanOrEqual(1)
  })

  test('laptop, connection and server are three separate things, in that order', async ({ page, viewport }) => {
    const boxes = await Promise.all(['.laptop', '.wire', '.server'].map((part) => demo(page).locator(part).boundingBox()))
    const [start, size] = viewport!.width < 700 ? (['y', 'height'] as const) : (['x', 'width'] as const)
    for (const [i, box] of boxes.slice(1).entries()) expect(box![start]).toBeGreaterThanOrEqual(boxes[i]![start] + boxes[i]![size] - 1)
    await expect(demo(page).locator('.laptop .place')).toHaveText('Your laptop')
    await expect(demo(page).locator('.server .place')).toHaveText('Your server')
    await expect(demo(page).locator('.wire .on')).toHaveText(/SSH\s*connected/)
    await expect(demo(page).locator('.server [data-slot]')).toHaveCount(10)
  })

  test('the bar says what the recorded bar says', async ({ page }) => {
    const cols = Number(await terminalWindow(page).getAttribute('data-cols'))
    const recording = await (await page.request.get(`/stage-${cols}.json`)).json()
    const row = recording.screens['1'][0][1].at(-1)
    const recorded = squeeze(recording.lines[row].replace(/<[^>]+>/g, '').replace(/&amp;/g, '&'))
    expect(squeeze(await bar(page).evaluate((element) => element.textContent!))).toBe(recorded)
    test.skip(cols < 110, 'a narrow bar has numbers only')
    expect(recorded).toContain('pTTY')
    expect(recorded).toMatch(/\w+@server/)
  })

  test('without a connection the laptop shows its own prompt and no pTTY bar', async ({ page }) => {
    await step(page, 2).click()
    await expect(demo(page)).toHaveClass(/offline/)
    await expect(demo(page).locator('.wire .off')).toBeVisible()
    await expect(screen(page)).toContainText('Broken pipe')
    await expect(screen(page)).toContainText('you@laptop')
    await expect(bar(page)).toBeHidden()
    await expect(terminalWindow(page).locator('.titlebar')).toContainText('you@laptop')
    await step(page, 3).click()
    await expect(demo(page).locator('.wire .on')).toBeVisible()
    await expect(bar(page)).toBeVisible()
    await expect(screen(page)).toContainText('Upgrading the system')
    await expect(tab(page, 5)).toHaveAttribute('data-state', 'asleep')
  })

  test('the server shows the number that the recorded screen shows', async ({ page }) => {
    const onScreen = Number(/(\d+) of 480/.exec(await screen(page).innerText())?.[1])
    expect(onScreen).toBeGreaterThan(0)
    expect(await count(page)).toBe(onScreen)
  })

  test('a step shows its console, lights its tab and updates the server', async ({ page }) => {
    await step(page, 4).click()
    await current(page, 4)
    await expect(tab(page, 2)).toHaveAttribute('data-state', 'here')
    await expect(tab(page, 1)).toHaveAttribute('data-state', 'running')
    await expect(screen(page)).toContainText('Run this command?')
    await expect(page.locator('[data-say]')).toContainText('Amber means')
    await step(page, 5).click()
    await expect(page.locator("[data-slot='5']")).toHaveAttribute('data-state', 'idle')
    await expect(page.locator("[data-slot='5'] [data-name]")).toHaveText('bash')
  })

  test('nothing around the terminal moves from step to step', async ({ page }) => {
    const layout = () =>
      demo(page).evaluate((root) => {
        const top = (selector: string) => Math.round(root.querySelector(selector)!.getBoundingClientRect().top)
        const start = top('.stage')
        return ['[data-play]', '.server', '.wire', '.note'].map((selector) => top(selector) - start).join()
      })
    const seen = new Set<string>()
    for (const n of [1, 2, 3, 4, 5]) {
      await step(page, n).click()
      await current(page, n)
      seen.add(await layout())
    }
    await tab(page, 11).click()
    seen.add(await layout())
    expect([...seen]).toHaveLength(1)
  })

  test('rests on the first step when the visitor asks for less motion, and still answers a click', async ({ page }) => {
    await page.clock.install()
    await page.reload({ waitUntil: 'networkidle' })
    const before = await demo(page).innerText()
    await page.clock.runFor(RUN_MS)
    expect(await demo(page).innerText()).toBe(before)
    await current(page, 1)
    await expect(page.locator('[data-play]')).toHaveAttribute('data-state', 'play')
    await expect(screen(page)).toContainText('Upgrading the system')
    const packages = await count(page)
    await page.locator('[data-next]').click()
    await current(page, 2)
    expect(await count(page)).toBeGreaterThan(packages)
  })

  test('says that the screens are recorded and which programs are scripts', async ({ page }) => {
    await expect(demo(page)).toContainText('Recorded from the real program.')
    await expect(demo(page)).toContainText('scripts that print fixed text')
    await expect(demo(page).locator('a[href="/use/#try"]')).toBeVisible()
  })
})

for (const file of ['stage-48', 'stage-120', 'screens-48', 'screens-120']) {
  test(`${file}: the upgrade has a number in every frame, and it never falls`, async ({ page }) => {
    const { lines, screens } = await (await page.request.get(`/${file}.json`)).json()
    const numbers = screens['1'].map(([, rows]: [number, number[]]) =>
      // A frame without the number counts as a fall.
      Number(/(\d+) of 480/.exec(rows.map((row) => lines[row].replace(/<[^>]+>/g, '')).join('\n'))?.[1] ?? -1),
    )
    expect(numbers.length).toBeGreaterThan(100)
    expect(numbers).toEqual([...numbers].sort((a, b) => a - b))
  })
}

test.describe('the demo in motion', () => {
  test.beforeEach(async ({ page }) => {
    await page.goto('/', { waitUntil: 'networkidle' })
  })

  test('a click stops the automatic run', async ({ page }) => {
    await expect(page.locator('[data-play]')).toHaveAttribute('data-state', 'pause')
    await tab(page, 3).click()
    await expect(page.locator('[data-play]')).toHaveAttribute('data-state', 'play')
    await expect(tab(page, 3)).toHaveAttribute('data-state', 'here')
    await page.waitForTimeout(6000)
    await expect(tab(page, 3)).toHaveAttribute('data-state', 'here')
  })

  test('a sleeping console wakes in front of the visitor', async ({ page }) => {
    await step(page, 4).click()
    await expect(tab(page, 5)).toHaveAttribute('data-state', 'asleep')
    await step(page, 5).click()
    await expect(tab(page, 5)).toHaveAttribute('data-state', 'waking')
    await expect(screen(page).locator('.row').first()).toHaveText('')
    await expect(tab(page, 5)).toHaveAttribute('data-state', 'here')
    await expect(screen(page)).toContainText('@server')
  })

  test('the server keeps counting while the connection is gone', async ({ page }) => {
    await step(page, 2).click()
    await expect(demo(page)).toHaveClass(/offline/)
    const before = await count(page)
    await expect.poll(() => count(page), { timeout: 8000 }).toBeGreaterThan(before + 5)
    await expect(demo(page)).toHaveClass(/offline/)
  })

  test('plays by itself to the last step and offers to play again', async ({ page }) => {
    test.setTimeout(RUN_MS + 15_000)
    await expect(page.locator('[data-play]')).toHaveAttribute('data-state', 'pause')
    await current(page, 1)
    await expect(step(page, 5)).toHaveAttribute('aria-current', 'step', { timeout: RUN_MS })
    await expect(page.locator('[data-play]')).toHaveAttribute('data-state', 'replay', { timeout: RUN_MS })
    await expect(page.locator('[data-play]')).toContainText('Again')
  })

  test('the keys of a step go down together', async ({ page }) => {
    await step(page, 4).click()
    const keys = step(page, 4).locator('xpath=..').locator('.key.down')
    await expect(keys).toHaveCount(2)
    await expect(keys).toHaveCount(0)
  })
})
