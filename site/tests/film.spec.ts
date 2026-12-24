/** The demo as a film: every step starts from a cause the visitor can see, and the visitor can take over at any moment. */
import { expect, test } from '@playwright/test'
import { STEPS } from '../src/lib/demo'
import { tie } from '../src/lib/words'
import { arrive, bar, count, current, demo, openBeforeFilm, RUN_MS, screen, seen, step, tab, watch } from './demo'

const COMMAND = 'ssh -t server ptty'
const PROMPT = 'you@laptop:~$'
/** The agent in console 2: its question, what the screen says once it has its answer, and its input field. */
const QUESTION = 'Would you like to run the following command?'
const ANSWERED = 'You approved'
const FIELD = 'Ask Codex to do anything'
/** The entries of a log that start with a word, without that word, each change once. */
const only = (log: string[], kind: string) =>
  log
    .filter((entry) => entry.startsWith(`${kind} `))
    .map((entry) => entry.slice(kind.length + 1))
    .filter((entry, i, all) => entry !== all[i - 1])
/** The position of each of `wanted` in `log`, which must rise. */
const inOrder = (log: string[], wanted: string[]) => {
  const places = wanted.map((entry) => log.indexOf(entry))
  expect(places, `${wanted.join(' → ')} in ${log.join(' | ')}`).toEqual([...places].sort((a, b) => a - b))
  expect(Math.min(...places)).toBeGreaterThanOrEqual(0)
}

/** How far the line that leads to step `n` is drawn. */
const lineOf = (page: Page, n: number) =>
  step(page, n).evaluate((button) => getComputedStyle(button.closest('li')!, '::before').backgroundSize)

test.describe('the demo in motion', () => {
  test.beforeEach(async ({ page }) => {
    await page.goto('/', { waitUntil: 'networkidle' })
  })

  test('opens on the laptop\'s own prompt, types the command, waits, and only then shows pTTY', async ({ page }) => {
    await openBeforeFilm(page, watch)
    await expect(page.locator('[data-play]')).toHaveAttribute('data-state', 'pause')
    await expect(bar(page)).toBeVisible({ timeout: 10_000 })
    await expect(screen(page)).toContainText('Upgrading the system')
    const log = await seen(page)
    const typed = only(log, 'line').filter((line) => line.startsWith(PROMPT))
    expect(typed[0]).toBe(PROMPT)
    // Key by key: every line is the one before it and one more character.
    const lengths = typed.map((line) => line.length)
    expect(new Set(lengths).size).toBeGreaterThanOrEqual(COMMAND.length - 2)
    expect(lengths).toEqual([...lengths].sort((a, b) => a - b))
    expect(typed.at(-1)).toBe(`${PROMPT} ${COMMAND}`)
    inOrder(log, [`line ${PROMPT}`, `line ${PROMPT} ${COMMAND}`, 'down Enter', 'wire dial', 'wire on', 'tab 1'])
  })

  test('the same film plays when a person chooses the first step', async ({ page }) => {
    await arrive(page)
    await expect(bar(page)).toBeVisible({ timeout: 10_000 })
    await step(page, 1).click()
    await expect(bar(page)).toBeHidden()
    await watch(page)
    await expect(bar(page)).toBeVisible({ timeout: 10_000 })
    inOrder(await seen(page), [`line ${PROMPT}`, `line ${PROMPT} ${COMMAND}`, 'down Enter', 'wire dial', 'wire on'])
  })

  test('coming back: on the terminal that lost the connection, arrow up, Enter, a wait, then pTTY', async ({ page }) => {
    await step(page, 3).click()
    await watch(page)
    await expect(screen(page)).toContainText('Broken pipe')
    const before = await count(page)
    await expect(bar(page)).toBeVisible({ timeout: 10_000 })
    const log = await seen(page)
    inOrder(log, ['wire lost', `line ${PROMPT}`, 'down ↑', `line ${PROMPT} ${COMMAND}`, 'down Enter', 'wire dial', 'wire on', 'tab 1'])
    await expect(screen(page)).toContainText('Upgrading the system')
    expect(await count(page)).toBeGreaterThan(before)
  })

  test('the connection goes, the picture stands still, and the server is what the eye is led to', async ({ page }) => {
    await step(page, 2).click()
    await expect(demo(page)).toHaveAttribute('data-line', 'lost')
    await expect(demo(page)).toHaveClass(/frozen/)
    await expect(page.locator('.steps .say:visible')).toHaveText(tie('The Wi-Fi is gone. Nothing is lost: on the server the upgrade goes on.'))
    await expect(page.locator('.server .alive')).toHaveCSS('opacity', '1')
    const lit = await page.locator("[data-slot='1']").evaluate((row) => getComputedStyle(row).outlineColor)
    expect(lit).toBe('rgb(135, 215, 135)')
    await expect(demo(page)).toHaveClass(/offline/)
    await expect(screen(page)).toContainText('Broken pipe')
    const before = await count(page)
    await expect.poll(() => count(page), { timeout: 12_000 }).toBeGreaterThan(before + 5)
  })

  test('switching: F2 opens the agent that waits, Enter answers it, then one key after another opens its console', async ({ page }) => {
    await step(page, 4).click()
    await watch(page)
    await expect(tab(page, 2)).toHaveAttribute('data-state', 'here', { timeout: 10_000 })
    await expect(screen(page)).toContainText(QUESTION)
    await expect(screen(page)).not.toContainText(ANSWERED)
    await expect(screen(page)).toContainText(ANSWERED, { timeout: 12_000 })
    // Nobody answers behind the visitor's back: the key goes down and the sentence says who pressed it.
    await expect(page.locator('.steps .say:visible')).toHaveText(tie('The agent asks. You press Enter for yes, and it works on.'))
    await expect(screen(page)).toContainText(FIELD)
    await expect(tab(page, 4)).toHaveAttribute('data-state', 'here', { timeout: 12_000 })
    await expect(step(page, 4).locator('xpath=..').locator('.key.down')).toHaveCount(0, { timeout: 12_000 })
    const log = await seen(page)
    inOrder(log, ['tab 1', 'down Ctrl', 'down F2', 'tab 2', 'down Enter'])
    const walk = log.slice(log.indexOf('down Enter'))
    for (const n of [1, 2, 3, 4]) expect(walk, `the key of console ${n} goes down`).toContain(`down F${n}`)
    expect(only(log, 'tab')).toEqual(['1', '2', '1', '2', '3', '4'])
  })

  test('the last step wakes a console, then rests on console 1 and the upgrade that still runs', async ({ page }) => {
    await step(page, 5).click()
    await watch(page)
    await expect(page.locator('.steps .say:visible')).toHaveText(tie('And back to console 1. The upgrade still runs.'), { timeout: 12_000 })
    await expect(tab(page, 1)).toHaveAttribute('data-state', 'here', { timeout: 12_000 })
    await expect(screen(page)).toContainText('Upgrading the system')
    inOrder(await seen(page), ['down F5', 'tab 5', 'down F1'])
    await expect(tab(page, 5)).toHaveAttribute('data-state', 'idle')
    const before = await count(page)
    await expect.poll(() => count(page), { timeout: 12_000 }).toBeGreaterThan(before + 3)
  })

  test('until the terminal is in view nothing runs: no line fills, and the button offers Play', async ({ page, viewport }) => {
    await page.setViewportSize({ width: viewport!.width, height: 500 })
    await page.reload({ waitUntil: 'networkidle' })
    const line = () => page.locator("[data-step='1']").evaluate((next) => getComputedStyle(next.closest('li')!, '::before').animationName)
    await expect(page.locator('[data-play]')).toHaveAttribute('data-state', 'play')
    expect(await line()).toBe('none')
    await page.setViewportSize(viewport!)
    await arrive(page)
    await expect(page.locator('[data-play]')).toHaveAttribute('data-state', 'pause')
    expect(await line()).toContain('step-fill')
  })

  test('a click stops the automatic run', async ({ page }) => {
    await arrive(page)
    await expect(page.locator('[data-play]')).toHaveAttribute('data-state', 'pause')
    await expect(bar(page)).toBeVisible({ timeout: 10_000 })
    await tab(page, 3).click()
    await expect(page.locator('[data-play]')).toHaveAttribute('data-state', 'play')
    await expect(tab(page, 3)).toHaveAttribute('data-state', 'here')
    await page.waitForTimeout(8000)
    await expect(tab(page, 3)).toHaveAttribute('data-state', 'here')
  })

  test('Pause holds the film and the upgrade in the middle of a step, and Play goes on from there', async ({ page }) => {
    await arrive(page)
    const play = page.locator('[data-play]')
    await current(page, 2)
    await expect(screen(page)).toContainText('Broken pipe')
    await play.click()
    await expect(play).toHaveAttribute('data-state', 'play')
    const [picture, packages] = [await screen(page).innerText(), await count(page)]
    const line = await lineOf(page, 3)
    await page.waitForTimeout(STEPS[1]!.ms)
    await current(page, 2)
    expect(await screen(page).innerText()).toBe(picture)
    expect(await count(page)).toBe(packages)
    expect(await lineOf(page, 3)).toBe(line)
    expect(await demo(page).evaluate((root) => root.getAnimations({ subtree: true }).filter(({ playState }) => playState === 'running').length)).toBe(0)
    await play.click()
    await expect(play).toHaveAttribute('data-state', 'pause')
    await current(page, 3)
    // Whatever the visitor does instead of Play lets time run again.
    await play.click()
    await step(page, 1).click()
    const before = await count(page)
    await expect.poll(() => count(page), { timeout: 12_000 }).toBeGreaterThan(before)
  })

  test('a console opened while another one still wakes up shows its screen', async ({ page }) => {
    await step(page, 4).click()
    await tab(page, 7).click()
    await tab(page, 1).click()
    expect(await screen(page).innerText()).toContain('Upgrading the system')
  })

  test('a tab clicked while a step is about to act stays open', async ({ page }) => {
    await step(page, 4).click()
    await tab(page, 3).click()
    await page.waitForTimeout(2500)
    await expect(tab(page, 3)).toHaveAttribute('data-state', 'here')
    await expect(page.locator('[data-free]')).toContainText('Console 3')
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

  test('a closed window stops nothing on the server', async ({ page }) => {
    await arrive(page)
    await expect(bar(page)).toBeVisible({ timeout: 10_000 })
    await demo(page).locator('[data-close]:visible').click()
    const before = await count(page)
    await expect.poll(() => count(page), { timeout: 12_000 }).toBeGreaterThan(before + 5)
    await demo(page).locator('[data-open]').click()
    await page.keyboard.press('ArrowUp')
    await page.keyboard.press('Enter')
    await expect(bar(page)).toBeVisible()
    expect(Number(/(\d+) of 480/.exec(await screen(page).innerText())?.[1])).toBeGreaterThan(before + 5)
  })

  test('the sentence stands still while the command beside it is typed', async ({ page }) => {
    await step(page, 1).click()
    const places = await page.evaluate(async () => {
      const seen = new Set<number>()
      const until = performance.now() + 2300
      while (performance.now() < until) {
        seen.add(Math.round(document.querySelector('.steps li:has([aria-current]) .part[data-on] .say')!.getBoundingClientRect().left))
        await new Promise(requestAnimationFrame)
      }
      return [...seen]
    })
    expect(places).toHaveLength(1)
  })

  test('one part of a step stands at a time: what the hands do, and the sentence beside it', async ({ page }) => {
    await step(page, 4).click()
    await expect(page.locator('.steps .say:visible')).toHaveCount(1)
    await expect(page.locator('.steps .key:visible')).toHaveText(['Ctrl', 'F2'])
    await expect(page.locator('.steps .key:visible')).toHaveText(['Enter'], { timeout: 12_000 })
    await expect(page.locator('.steps .say:visible')).toHaveCount(1)
  })

  test('plays by itself to the last step and offers to play again', async ({ page }) => {
    test.setTimeout(RUN_MS + 15_000)
    await current(page, 1)
    await arrive(page)
    await expect(page.locator('[data-play]')).toHaveAttribute('data-state', 'pause')
    await expect(step(page, 5)).toHaveAttribute('aria-current', 'step', { timeout: RUN_MS })
    await expect(page.locator('[data-play]')).toHaveAttribute('data-state', 'replay', { timeout: RUN_MS })
    await expect(page.locator('[data-play]')).toContainText('Again')
  })
})
