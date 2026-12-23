/** The first page: short, one guided demo, the colour switch, and no flash while it loads. */
import { expect, test, type Page } from '@playwright/test'
import { PAGES, words } from './site'

/** Words outside the demo, the header and the footer. The first page is for choosing, not for learning. */
const MOST_WORDS = 155
const MOST_SCREENS = 4
const STEP_NAMES = ['Connect', 'Switch', 'Wake', 'Lose the connection', 'Come back']
/** Five steps of 4.8 seconds each, and a margin. */
const TOUR_MS = 32_000
const DARK_GROUND = 'rgb(30, 32, 34)'
const LIGHT_GROUND = 'rgb(217, 217, 212)'
/** A slow phone connection: 400 ms each way, 50 kB a second. */
const SLOW = { offline: false, latency: 400, downloadThroughput: 50_000, uploadThroughput: 20_000 }

const tab = (page: Page, n: number) => page.locator(`[data-tour] [data-tab='${n}']`)
const step = (page: Page, n: number) => page.locator(`[data-step='${n - 1}']`)
const count = async (page: Page) => Number(await page.locator('[data-count]').innerText())

test.describe('the first page', () => {
  test.beforeEach(async ({ page }) => {
    await page.emulateMedia({ reducedMotion: 'reduce' })
    await page.goto('/', { waitUntil: 'networkidle' })
  })

  test('is short: few words and few screens', async ({ page, viewport }) => {
    expect(await words(page, 'main', '[data-tour]')).toBeLessThanOrEqual(MOST_WORDS)
    test.skip(viewport!.width < 1000, 'the height is promised for a desktop window')
    const height = await page.evaluate(() => document.documentElement.scrollHeight)
    expect(height).toBeLessThanOrEqual(MOST_SCREENS * viewport!.height)
  })

  test('puts the install command and the star side by side near the top', async ({ page, viewport }) => {
    test.skip(viewport!.width < 1000, 'on a phone the demo comes first and the two stack')
    const command = await page.locator('.get .command').boundingBox()
    const star = await page.locator('.get [data-star]').boundingBox()
    expect(command!.y + command!.height).toBeLessThan(viewport!.height / 2)
    expect(Math.round(star!.y)).toBe(Math.round(command!.y))
    expect(Math.round(star!.height)).toBe(Math.round(command!.height))
  })

  test('links every other page, and ends with the words, the name and the star', async ({ page }) => {
    for (const path of PAGES.slice(1)) await expect(page.locator(`main .tiles a[href='${path}']`)).toBeVisible()
    const last = page.locator('main > :last-child')
    await expect(last.locator('blockquote')).toBeVisible()
    const quote = await last.locator('blockquote').boundingBox()
    const name = await last.locator('figcaption').boundingBox()
    const star = await last.locator('[data-star]').boundingBox()
    expect(name!.y - (quote!.y + quote!.height)).toBeLessThan(32)
    expect(star!.y).toBeGreaterThan(name!.y + name!.height)
  })

  test('the demo has five numbered steps, each with its keys or its command', async ({ page }) => {
    await expect(page.locator('[data-step] .name')).toHaveText(STEP_NAMES)
    await expect(step(page, 2).locator('.cap')).toHaveText(['Ctrl', 'F2'])
    await expect(step(page, 3).locator('.cap')).toHaveText(['Ctrl', 'F5'])
    await expect(step(page, 1).locator('code')).toHaveText('ssh -t server ptty')
    await expect(step(page, 5).locator('code')).toHaveText('ssh -t server ptty 1')
    await expect(page.locator('[data-step] .say:visible')).toHaveCount(1)
  })

  test('says that the screens are recorded and which programs are scripts', async ({ page }) => {
    await expect(page.locator('[data-tour]')).toContainText('Recorded from the real program.')
    await expect(page.locator('[data-tour]')).toContainText('scripts that print fixed text')
    await expect(page.locator('[data-tour]')).not.toContainText('simplified')
    await expect(page.locator('[data-tour] a[href="/use/#try"]')).toBeVisible()
  })

  test('the server shows the number that the recorded screen shows', async ({ page }) => {
    const onScreen = Number(/(\d+) of 480/.exec(await page.locator('[data-screen]').innerText())?.[1])
    expect(onScreen).toBeGreaterThan(0)
    expect(await count(page)).toBe(onScreen)
    await step(page, 2).click()
    await expect(page.locator('[data-screen]')).toContainText('Run this command?')
    expect(await count(page)).toBe(onScreen)
  })

  test('a step shows its console and lights its tab', async ({ page }) => {
    await step(page, 2).click()
    await expect(step(page, 2)).toHaveAttribute('aria-current', 'step')
    await expect(tab(page, 2)).toHaveAttribute('data-state', 'here')
    await expect(tab(page, 1)).toHaveAttribute('data-state', 'running')
    await expect(page.locator('[data-say]')).toContainText('Amber means')
  })

  test('without a connection the screen says so, and coming back shows console 1', async ({ page }) => {
    await step(page, 4).click()
    await expect(page.locator('[data-stage]')).toHaveClass(/offline/)
    await expect(page.locator('[data-wire] .off')).toBeVisible()
    await expect(page.locator('[data-screen]')).toContainText('Broken pipe')
    await step(page, 5).click()
    await expect(page.locator('[data-wire] .on')).toBeVisible()
    await expect(page.locator('[data-screen]')).toContainText('Upgrading the system')
    await expect(tab(page, 5)).toHaveAttribute('data-state', 'idle')
  })

  test('nothing around the terminal moves from step to step', async ({ page }) => {
    const layout = () =>
      page.locator('[data-tour]').evaluate((tour) => {
        const top = (selector: string) => Math.round(tour.querySelector(selector)!.getBoundingClientRect().top)
        const start = top('.terminal')
        // The open caption moves the step rows by design; the list as a whole keeps its height.
        return ['[data-play]', '.server', '.wire'].map((selector) => top(selector) - start).join()
      })
    const seen = new Set<string>()
    for (const n of [1, 2, 3, 4, 5]) {
      await step(page, n).click()
      await expect(step(page, n)).toHaveAttribute('aria-current', 'step')
      seen.add(await layout())
    }
    expect([...seen]).toHaveLength(1)
  })

  test('stands still when the visitor asks for less motion', async ({ page }) => {
    await page.clock.install()
    await page.reload({ waitUntil: 'networkidle' })
    const before = await page.locator('[data-tour]').innerText()
    await page.clock.runFor(TOUR_MS)
    expect(await page.locator('[data-tour]').innerText()).toBe(before)
    await expect(page.locator('[data-play]')).toHaveAttribute('data-state', 'play')
  })
})

test.describe('the demo in motion', () => {
  test.beforeEach(async ({ page }) => {
    await page.goto('/', { waitUntil: 'networkidle' })
  })

  test('a sleeping console wakes in front of the visitor', async ({ page }) => {
    await expect(tab(page, 5)).toHaveAttribute('data-state', 'asleep')
    await step(page, 3).click()
    await expect(tab(page, 5)).toHaveAttribute('data-state', 'waking')
    await expect(page.locator('[data-screen] .row').first()).toHaveText('')
    await expect(tab(page, 5)).toHaveAttribute('data-state', 'here')
    await expect(page.locator('[data-screen]')).toContainText('dev@server')
  })

  test('the server keeps counting while the connection is gone', async ({ page }) => {
    await step(page, 4).click()
    await expect(page.locator('[data-stage]')).toHaveClass(/offline/)
    const before = await count(page)
    await expect.poll(() => count(page), { timeout: 8000 }).toBeGreaterThan(before + 5)
    await expect(page.locator('[data-stage]')).toHaveClass(/offline/)
  })

  test('plays by itself to the last step and offers to play again', async ({ page }) => {
    test.setTimeout(TOUR_MS + 15_000)
    await expect(page.locator('[data-play]')).toHaveAttribute('data-state', 'pause')
    await expect(step(page, 5)).toHaveAttribute('aria-current', 'step', { timeout: TOUR_MS })
    await expect(page.locator('[data-play]')).toHaveAttribute('data-state', 'replay', { timeout: TOUR_MS })
    await expect(page.locator('[data-play]')).toContainText('Play again')
  })

  test('the keys of a step go down together', async ({ page }) => {
    await step(page, 2).click()
    await expect(step(page, 2).locator('.cap.down')).toHaveCount(2)
    await expect(step(page, 2).locator('.cap.down')).toHaveCount(0)
  })
})

test.describe('colours', () => {
  const ground = (page: Page) => page.evaluate(() => getComputedStyle(document.documentElement).backgroundColor)

  test('the switch sets the theme and the next page keeps it', async ({ page, colorScheme }) => {
    const [other, colour] = colorScheme === 'dark' ? ['light', LIGHT_GROUND] : ['dark', DARK_GROUND]
    await page.goto('/')
    await page.locator(`[data-theme-set='${other}']`).click()
    await expect(page.locator(`[data-theme-set='${other}']`)).toHaveAttribute('aria-pressed', 'true')
    expect(await ground(page)).toBe(colour)
    await page.goto('/use/')
    expect(await ground(page)).toBe(colour)
    await expect(page.locator(`[data-theme-set='${other}']`)).toHaveAttribute('aria-pressed', 'true')
    await page.locator(`[data-theme-set='system']`).click()
    expect(await ground(page)).toBe(colorScheme === 'dark' ? DARK_GROUND : LIGHT_GROUND)
    expect(await page.evaluate(() => localStorage.getItem('theme'))).toBeNull()
  })
})

for (const path of PAGES) {
  test(`${path} is styled at its first paint, on a slow connection`, async ({ page, colorScheme }) => {
    const other = colorScheme === 'dark' ? 'light' : 'dark'
    // What the page looks like at the moment the browser first paints content.
    await page.addInitScript((theme) => {
      localStorage.setItem('theme', theme)
      new PerformanceObserver((list, observer) => {
        if (!list.getEntriesByName('first-contentful-paint').length) return
        observer.disconnect()
        const style = getComputedStyle(document.documentElement)
        Object.assign(window, {
          firstPaint: {
            ground: style.backgroundColor,
            theme: document.documentElement.dataset.theme,
            js: document.documentElement.classList.contains('js'),
            header: document.querySelector('body > header') && getComputedStyle(document.querySelector('body > header')!).display,
            pending: document.querySelectorAll('link[rel=stylesheet]').length,
            late: document.querySelectorAll('body style').length,
          },
        })
      }).observe({ type: 'paint', buffered: true })
    }, other)
    const client = await page.context().newCDPSession(page)
    await client.send('Network.enable')
    await client.send('Network.setCacheDisabled', { cacheDisabled: true })
    await client.send('Network.emulateNetworkConditions', SLOW)
    await page.goto(path, { waitUntil: 'load', timeout: 60_000 })
    await expect.poll(() => page.evaluate(() => 'firstPaint' in window)).toBe(true)
    expect(await page.evaluate(() => (window as unknown as { firstPaint: object }).firstPaint)).toEqual({
      ground: other === 'dark' ? DARK_GROUND : LIGHT_GROUND,
      theme: other,
      js: true,
      header: 'grid',
      pending: 0,
      late: 0,
    })
  })
}
