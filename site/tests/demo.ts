/** What the specs of the demo share. */
import { expect, type Locator, type Page } from '@playwright/test'

/** The five steps take about 46 seconds; the rest is a margin. */
export const RUN_MS = 60_000

export const demo = (page: Page) => page.locator('[data-demo]')
export const terminalWindow = (page: Page) => page.locator('[data-demo] .window:visible')
export const screen = (page: Page) => terminalWindow(page).locator('.screen')
export const bar = (page: Page) => terminalWindow(page).locator('.bar')
export const tab = (page: Page, n: number) => terminalWindow(page).locator(`[data-tab='${n}']`)
export const step = (page: Page, n: number) => page.locator(`[data-step='${n - 1}']`)
export const current = (page: Page, n: number) => expect(step(page, n)).toHaveAttribute('aria-current', 'step')
export const count = async (page: Page) => Number(await page.locator('[data-count]').innerText())
/** Too low a window for the terminal, so the film waits until the test looks on. */
const LOW = 240
/** Open the first page with the film still waiting, call `look`, then give the window its height back: the film starts. */
export async function openBeforeFilm(page: Page, look: (page: Page) => Promise<unknown>) {
  const size = page.viewportSize()!
  await page.setViewportSize({ width: size.width, height: LOW })
  await page.goto('/', { waitUntil: 'networkidle' })
  await look(page)
  await page.setViewportSize(size)
  await arrive(page)
}
/** Scroll until the terminal is in view: the film waits for that. */
export const arrive = (page: Page) => terminalWindow(page).scrollIntoViewIfNeeded()
/** The state of the line, in words, beside "Your computer". */
export const lineWord = (page: Page) => page.locator('[data-demo] [data-line-word]')
export const squeeze = (text: string) => text.replace(/\s+/g, ' ').trim()

/** Write down the texts of one element, each change once: on a busy computer a short one is over before a test can look. */
export const record = (element: Locator) =>
  element.evaluateHandle((node) => {
    const all: string[] = []
    let last = node.textContent!
    const note = () => node.textContent !== last && all.push((last = node.textContent!))
    new MutationObserver(note).observe(node, { childList: true, characterData: true, subtree: true })
    return all
  })

/**
 * Write down, in order, what happens on the stage from now on: every change of
 * the line, of the open tab, of a key beside the steps, and of the last line of
 * the laptop's own screen. Read it back with `seen`.
 */
export const watch = (page: Page) =>
  page.evaluate(() => {
    const root = document.querySelector<HTMLElement>('[data-demo]')!
    const log: string[] = []
    const note = (entry: string) => log.at(-1) !== entry && log.push(entry)
    const look = () => {
      note(`wire ${root.dataset.line}`)
      const shown = [...root.querySelectorAll<HTMLElement>('.window')].find((frame) => frame.checkVisibility())!
      const open = shown.querySelector<HTMLElement>("[data-tab][data-state='here'], [data-tab][data-state='waking']")
      if (!root.classList.contains('offline') && open) note(`tab ${open.dataset.tab}`)
      const lines = shown.querySelector<HTMLElement>('.screen')!.innerText.split('\n').filter((line) => line.trim())
      if (root.classList.contains('offline')) note(`line ${lines.at(-1) ?? ''}`)
      for (const key of root.querySelectorAll('.steps li:has([aria-current]) .key.down')) note(`down ${key.textContent}`)
    }
    new MutationObserver(look).observe(root, { subtree: true, childList: true, attributes: true, characterData: true })
    look()
    Object.assign(window, { stageLog: log })
  })

export const seen = (page: Page) => page.evaluate(() => (window as unknown as { stageLog: string[] }).stageLog)
