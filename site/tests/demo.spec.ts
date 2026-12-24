/** The guided demo of the first page: a terminal window, a connection and a server, and every way to drive it. The film: film.spec.ts. */
import { expect, test } from '@playwright/test'
import { bar, count, current, demo, RUN_MS, screen, squeeze, step, tab, terminalWindow } from './demo'

const STEP_NAMES = ['Connect', 'SSH drops', 'Come back', 'Switch', 'Wake']
const TABS = Array.from({ length: 12 }, (_, i) => i + 1)
const BELL = 'https://github.com/zentala/pTTY/blob/main/docs/AGENTS.md#make-the-ai-cli-ring-the-bell'

test.describe('the demo', () => {
  test.beforeEach(async ({ page }) => {
    await page.emulateMedia({ reducedMotion: 'reduce' })
    await page.goto('/', { waitUntil: 'networkidle' })
  })

  test('has five steps that look like controls, each with its keys or its command', async ({ page }) => {
    await expect(page.locator('[data-step] .name')).toHaveText(STEP_NAMES)
    await expect(step(page, 4).locator('xpath=..').locator('.key')).toHaveText(['Ctrl', 'F2', 'Enter', 'Ctrl', 'F1', 'F2', 'F3', 'F4'])
    await expect(step(page, 3).locator('xpath=..').locator('.key')).toHaveText(['↑', 'Enter'])
    await expect(step(page, 5).locator('xpath=..').locator('.key')).toHaveText(['Ctrl', 'F5', 'Ctrl', 'F1'])
    await expect(step(page, 1).locator('xpath=..').locator('.key')).toHaveText(['Enter'])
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
    await tab(page, 3).click()
    await tab(page, 7).click()
    await expect(page.locator('[data-free]')).toHaveText('Console 7: a clean shell.')
  })

  test('the menu and the help stand over the console you came from, and the menu previews it', async ({ page, viewport }) => {
    await tab(page, 2).click()
    await tab(page, 11).click()
    await expect(screen(page)).toContainText('● codex')
    await expect(screen(page)).not.toContainText('Unpacking')
    // The narrow menu has no preview.
    if (viewport!.width > 1000) await expect(screen(page)).toContainText('Would you like to run the following command?')
    await tab(page, 12).click()
    await expect(screen(page)).not.toContainText(/Unpacking|480/)
    await tab(page, 1).click()
    await tab(page, 11).click()
    if (viewport!.width > 1000) await expect(screen(page)).toContainText('Unpacking')
    await expect(screen(page)).not.toContainText('Would you like')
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

  test('Back and Next walk the steps, and so do the arrow keys', async ({ page, viewport }) => {
    // On a phone the numbers go back: there is no room for a button that does the same.
    const back = page.locator('[data-prev]')
    const narrow = viewport!.width < 700
    if (narrow) await expect(back).toBeHidden()
    else await expect(back).toBeDisabled()
    await page.locator('[data-next]').click()
    await current(page, 2)
    await expect(step(page, 1)).toHaveAttribute('data-done', '')
    await (narrow ? step(page, 1) : back).click()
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
    const [frame, status, text] = await Promise.all([demo(page).locator('.laptop').boundingBox(), bar(page).boundingBox(), screen(page).boundingBox()])
    expect(status!.x).toBeGreaterThanOrEqual(frame!.x)
    expect(status!.x + status!.width).toBeLessThanOrEqual(frame!.x + frame!.width)
    expect(frame!.width - status!.width).toBeLessThanOrEqual(8)
    expect(frame!.y + frame!.height - (status!.y + status!.height)).toBeLessThanOrEqual(4)
    expect(Math.abs(status!.y - (text!.y + text!.height))).toBeLessThanOrEqual(1)
  })

  test('laptop, connection and server are three separate things, with the connection between them', async ({ page, viewport }) => {
    // On a phone the server stands above: a lost connection then shows both in one view.
    const parts = viewport!.width < 700 ? ['.server', '.wire', '.laptop'] : ['.laptop', '.wire', '.server']
    const boxes = await Promise.all(parts.map((part) => demo(page).locator(part).boundingBox()))
    const [start, size] = viewport!.width < 700 ? (['y', 'height'] as const) : (['x', 'width'] as const)
    for (const [i, box] of boxes.slice(1).entries()) expect(box![start]).toBeGreaterThanOrEqual(boxes[i]![start] + boxes[i]![size] - 1)
    await expect(demo(page).locator('.laptop .place')).toContainText('Your computer')
    await expect(demo(page).locator('.server .place')).toContainText('Your server')
    await expect(demo(page).locator(".wire [data-when='on']")).toHaveText('SSH')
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
    await expect(demo(page).locator(".wire [data-when='lost']")).toBeVisible()
    await expect(screen(page)).toContainText('Broken pipe')
    await expect(screen(page)).toContainText('you@laptop')
    await expect(bar(page)).toBeHidden()
    await step(page, 3).click()
    await expect(demo(page).locator(".wire [data-when='on']")).toBeVisible()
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
    // The walk through the consoles ends on the fourth; the agent in the second has its answer and works on.
    await expect(tab(page, 4)).toHaveAttribute('data-state', 'here')
    await expect(tab(page, 1)).toHaveAttribute('data-state', 'running')
    await expect(tab(page, 2)).toHaveAttribute('data-state', 'running')
    await expect(page.locator("[data-slot='4']")).toHaveAttribute('data-state', 'here')
    await expect(page.locator('[data-say]')).toContainText('walk through them')
    await expect(screen(page)).toContainText('GET /')
    await tab(page, 2).click()
    await expect(screen(page)).toContainText('You approved codex to run npm run db:migrate')
    await expect(screen(page)).toContainText('Ask Codex to do anything')
    await step(page, 5).click()
    await expect(page.locator("[data-slot='5']")).toHaveAttribute('data-state', 'idle')
    await expect(page.locator("[data-slot='5'] [data-name]")).toHaveText('bash')
    // The story ends where it began: on the upgrade that never stopped.
    await expect(tab(page, 1)).toHaveAttribute('data-state', 'here')
    await expect(screen(page)).toContainText('Upgrading the system')
  })

  for (const width of [390, 768, 1024, 1280]) {
    test(`${width} px: no sentence moves the terminal, and none runs under the controls`, async ({ page, viewport }) => {
      test.skip(viewport!.width > 1000 !== width > 1000, 'measured once')
      await page.setViewportSize({ width, height: 800 })
      const place = () => demo(page).evaluate((root) => Math.round(root.querySelector('.stage')!.getBoundingClientRect().top - root.getBoundingClientRect().top))
      const clear = async () => {
        const say = (await page.locator('.steps .say:visible').boundingBox())!
        const controls = (await demo(page).locator('.controls').boundingBox())!
        const apart = say.y + say.height <= controls.y + 1 || say.x + say.width <= controls.x || controls.y + controls.height <= say.y + 1
        expect(apart, await page.locator('.steps .say:visible').innerText()).toBe(true)
      }
      const start = await place()
      for (const n of TABS) {
        await tab(page, n).click()
        await clear()
        expect(await place(), `tab ${n}`).toBe(start)
      }
      await demo(page).locator('[data-close]:visible').click()
      await clear()
      expect(await place(), 'closed').toBe(start)
      await demo(page).locator('[data-open]').click()
      await clear()
      expect(await place(), 'opened again').toBe(start)
    })
  }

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
    await demo(page).locator('[data-close]:visible').click()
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

  test('says what one can do, then what is recorded', async ({ page }) => {
    const notes = demo(page).locator('.note p')
    await expect(notes).toHaveCount(2)
    await expect(notes.nth(0)).toContainText('Click a tab, or close the window.', { useInnerText: true })
    await expect(notes.nth(0).locator('a[href="/use/#try"]')).toBeVisible()
    await expect(notes.nth(1)).toContainText('Recorded from the real program.')
    await expect(notes.nth(1)).toContainText('scripts that print fixed text')
    await expect(page.locator(`.ideas a[href="${BELL}"]`)).toBeVisible()
  })

  test('the upgrade belongs to console 1 in the list of the server', async ({ page }) => {
    const first = page.locator("[data-slot='1']")
    await expect(first.locator('[data-name]')).toHaveText('apt')
    await expect(first.locator('[data-meter]')).toBeVisible()
    await expect(first.locator('[data-count]')).toBeVisible()
    await expect(page.locator('.server [data-meter]')).toHaveCount(1)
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
