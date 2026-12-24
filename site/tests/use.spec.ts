/** "Use": the terminal, its Play row, its keys and its controls fit in one window of a desktop browser, with the keys at the bottom. */
import { expect, test } from '@playwright/test'

const WINDOWS = [
  [1280, 720],
  [1280, 800],
  [1440, 900],
  [1920, 1080],
] as const
/** The status bar is the product: its text must be readable. */
const SMALLEST_PX = 12
const PARTS = { header: 'body > header', title: 'h1', window: '.monitor .window', life: '.monitor [data-life]', caption: '.player .caption', controls: '.player .controls', keys: '.player .deck' }

for (const [width, height] of WINDOWS) {
  test(`terminal, keys and controls fit in a window of ${width} by ${height}`, async ({ page, viewport }) => {
    test.skip(viewport!.width < 1000, 'promised for a desktop window')
    await page.setViewportSize({ width, height })
    await page.emulateMedia({ reducedMotion: 'reduce' })
    await page.goto('/use/', { waitUntil: 'networkidle' })
    const box = await page.evaluate((parts) => {
      const visible = (selector: string) => [...document.querySelectorAll<HTMLElement>(selector)].find((element) => element.checkVisibility())!
      return Object.fromEntries(Object.entries(parts).map(([name, selector]) => [name, visible(selector).getBoundingClientRect().toJSON()]))
    }, PARTS)
    expect(box.title.top).toBeGreaterThanOrEqual(box.header.bottom)
    expect(box.window.top).toBeGreaterThanOrEqual(box.title.bottom)
    expect(box.life.top).toBeGreaterThanOrEqual(box.window.bottom)
    for (const part of ['window', 'life', 'caption', 'controls'] as const) expect(box[part].bottom, part).toBeLessThanOrEqual(box.keys.top)
    expect(box.keys.bottom).toBeLessThanOrEqual(height)
    for (const part of Object.values(box)) expect(part.right).toBeLessThanOrEqual(width)
    const size = await page.locator('.monitor .terminal:visible .bar').evaluate((bar) => parseFloat(getComputedStyle(bar).fontSize))
    expect(size).toBeGreaterThanOrEqual(SMALLEST_PX)
  })
}

test('on a tablet the terminal has its panel beside it, and no empty strip', async ({ page, viewport }) => {
  test.skip(viewport!.width > 1000, 'the same for both colour themes; one width is enough')
  await page.setViewportSize({ width: 768, height: 1024 })
  await page.emulateMedia({ reducedMotion: 'reduce' })
  await page.goto('/use/', { waitUntil: 'networkidle' })
  const box = await page.evaluate(() => {
    const rect = (selector: string) => [...document.querySelectorAll<HTMLElement>(selector)].find((element) => element.checkVisibility())!.getBoundingClientRect().toJSON()
    return { keys: rect('.player .deck'), window: rect('.monitor .window'), monitor: rect('.monitor'), caption: rect('.player .caption'), controls: rect('.player .controls') }
  })
  expect(box.caption.left).toBeGreaterThan(box.window.right)
  expect(Math.round(box.controls.right)).toBe(Math.round(box.keys.right))
  expect(box.controls.bottom).toBeLessThanOrEqual(box.monitor.bottom + 1)
})

test('in the colour legend a name starts at the left edge of its tab', async ({ page, viewport }) => {
  test.skip(viewport!.width < 1000, 'on a phone the tab and its name stand side by side')
  await page.goto('/use/')
  const shifts = await page.locator('#colours .state').evaluateAll((all) =>
    all.map((state) => {
      const left = (selector: string) => state.querySelector(selector)!.getBoundingClientRect().left
      return [Math.round(left('.name') - left('.tab')), Math.round(left('dd') - left('.tab'))]
    }),
  )
  expect(shifts.flat().filter((shift) => shift !== 0)).toEqual([])
})

test('the mouse and the phone are two blocks, each with its heading and its picture', async ({ page }) => {
  await page.goto('/use/')
  await expect(page.locator('#mouse h2')).toHaveText('The mouse works too')
  await expect(page.locator('#mouse .bar .icon')).toHaveCount(1)
  await expect(page.locator('#phone h2')).toHaveText('All ten tabs fit a phone')
  await expect(page.locator('#phone .bar .tab')).toHaveCount(12)
})

test('Ctrl+B is the quiet second way, right under Ctrl+F1 to F10, and no key is Alt', async ({ page }) => {
  await page.goto('/use/')
  const rows = page.locator('#keys dl > div')
  await expect(rows.nth(0).locator('.key')).toHaveText(['Ctrl', 'F1', 'Ctrl', 'F10'])
  await expect(rows.nth(1).locator('.key')).toHaveText(['Ctrl', 'B', '1', '0'])
  await expect(rows.nth(1)).toContainText('The other way')
  await expect(rows.nth(4).locator('dt')).toHaveText(/←\s*or\s*→/)
  await expect(rows.nth(1)).toContainText('Ctrl+B is the key of tmux itself')
  await expect(rows.nth(5).locator('.key')).toHaveText(['Ctrl', 'B', 'R'])
  await expect(rows.nth(5)).toContainText('Reset this console: it ends the program that runs there and starts a new shell.')
  await expect(rows.nth(5)).toContainText('Press Ctrl+B, let go, then press R.')
  await expect(rows.nth(1)).toContainText('press Ctrl+B, let go, then press a digit')
  await expect(rows.nth(5)).toContainText('It asks first.')
  const sizes = await rows.evaluateAll((all) => all.slice(0, 2).map((row) => parseFloat(getComputedStyle(row.querySelector('dd')!).fontSize)))
  expect(sizes[1]).toBeLessThan(sizes[0]!)
  await expect(page.locator('main')).not.toContainText(/\bAlt\b/)
  await expect(page.locator('main')).toContainText('consoles of Linux')
})
