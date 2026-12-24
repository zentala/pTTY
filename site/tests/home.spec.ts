/** The first page: the value first, short, the colour switch, and no flash while it loads. The demo: demo.spec.ts. */
import { expect, test, type Page } from '@playwright/test'
import { PAGES, words } from './site'

/** Words outside the demo and the pictures of the four ideas. The first page is for choosing, not for learning. */
const MOST_WORDS = 160
/** The border of a machine in the demo, and a pixel of rounding. */
const FRAME_PX = 3
const MOST_SCREENS = 4
const DARK_GROUND = 'rgb(30, 32, 34)'
const LIGHT_GROUND = 'rgb(217, 217, 212)'
/** A slow phone connection: 400 ms each way, 50 kB a second. */
const SLOW = { offline: false, latency: 400, downloadThroughput: 50_000, uploadThroughput: 20_000 }

test.describe('the first page', () => {
  test.beforeEach(async ({ page }) => {
    await page.emulateMedia({ reducedMotion: 'reduce' })
    await page.goto('/', { waitUntil: 'networkidle' })
  })

  test('says the value first; what the name means stands in the footer', async ({ page, viewport }) => {
    await expect(page.locator('h1')).toHaveText('SSH drops. Your programs keep running.')
    const lead = page.locator('.hero .lead')
    await expect(lead).toContainText('Use pTTY instead of plain SSH.')
    await expect(lead).toContainText('Ten persistent terminals wait on your server.')
    await expect(lead).toContainText('Come back days later and carry on.')
    // Never a promise the program does not keep.
    await expect(page.locator('.hero')).not.toContainText(/never drops|does not drop|survives? a (server )?(restart|reboot)/i)
    await expect(page.locator('body > footer .made')).toContainText('pTTY is short for persistent TTY.')
    const title = await page.locator('h1').boundingBox()
    expect(title!.y).toBeLessThan(viewport!.height / 3)
  })

  test('says beside the demo that nothing is installed on your computer and that it is tmux', async ({ page, viewport }) => {
    const facts = page.locator('.hero .facts li')
    await expect(facts).toHaveText(['Nothing to install on your computer', 'tmux, set up for you'])
    const [last, demo] = await Promise.all([facts.nth(1).boundingBox(), page.locator('[data-demo]').boundingBox()])
    // On a phone the demo comes first, and the facts stand between it and the install command.
    if (viewport!.width >= 1000) expect(last!.y + last!.height).toBeLessThanOrEqual(demo!.y)
    else expect(last!.y).toBeGreaterThanOrEqual(demo!.y + demo!.height)
  })

  test('is short: few words and few screens', async ({ page, viewport }) => {
    expect(await words(page, 'main', '[data-demo], .show')).toBeLessThanOrEqual(MOST_WORDS)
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

  test('says where the install command runs, beside it, with a link to every step', async ({ page }) => {
    await expect(page.locator('.get .where')).toHaveText('Run it on your Linux server. All steps')
    await expect(page.locator('.get .where a')).toHaveAttribute('href', '/install/')
  })

  for (const [width, height] of [[1280, 720], [1366, 650], [1440, 790], [1920, 950]] as const) {
    test(`a window of ${width} by ${height} shows the terminal of the demo down to its tabs`, async ({ page, viewport }) => {
      test.skip(viewport!.width < 1000, 'promised for a desktop window')
      await page.setViewportSize({ width, height })
      const bar = await page.locator('[data-demo] .window:visible .bar').boundingBox()
      expect(bar!.y + bar!.height).toBeLessThanOrEqual(height)
      // The tabs are the last line of the box: a taller server list once left a black band below them.
      const laptop = await page.locator('[data-demo] .laptop').boundingBox()
      expect(laptop!.y + laptop!.height - bar!.y - bar!.height).toBeLessThanOrEqual(FRAME_PX)
    })
  }

  test('on a phone the server, the line and the terminal are in one view', async ({ page, viewport }) => {
    test.skip(viewport!.width > 1000, 'on a desktop they stand side by side')
    const height = await page.locator('.stage').evaluate((stage) => stage.getBoundingClientRect().height)
    expect(height).toBeLessThanOrEqual(viewport!.height * 0.75)
  })

  test('the four ideas have one width and one gap between them, and none looks like a link', async ({ page }) => {
    const boxes = await page.locator('.ideas li').evaluateAll((items) => items.map((item) => item.getBoundingClientRect().toJSON()))
    expect(boxes).toHaveLength(4)
    const widths = boxes.map((box) => box.width)
    expect(Math.max(...widths) - Math.min(...widths)).toBeLessThan(1)
    const row = boxes.filter((box) => Math.abs(box.top - boxes[0].top) < 2)
    const gaps = row.slice(1).map((box, i) => Math.round(box.left - row[i].right))
    expect(Math.max(0, ...gaps) - Math.min(...gaps, Math.max(0, ...gaps))).toBeLessThanOrEqual(1)
    await expect(page.locator('.ideas .card')).toHaveCount(0)
    const cut = await page.locator('.ideas li').evaluateAll((all) => all.map((item) => item.scrollWidth - item.clientWidth))
    expect(cut).toEqual([0, 0, 0, 0])
  })

  test('has the words, the name with its link and the star, then a card for every other page', async ({ page }) => {
    const words = page.locator('main .words')
    await expect(words.locator('blockquote')).toContainText('I built pTTY because I kept losing SSH sessions')
    await expect(words.locator('.ask')).toHaveText('If pTTY saves your work, give it a star.')
    await expect(words).not.toContainText('please')
    await expect(words.locator('figcaption a').first()).toHaveAttribute('href', 'https://www.linkedin.com/in/zentala')
    await expect(words.locator('figcaption svg.icon')).toBeVisible()
    const [quote, name, ask, button, big] = await Promise.all(
      ['blockquote', 'figcaption', '.ask', '[data-star]', '.big-star'].map((part) => words.locator(part).boundingBox()),
    )
    // The signature: close under the text, at its right. Then the ask, then the button at the left.
    expect(name!.y - (quote!.y + quote!.height)).toBeLessThan(16)
    expect(name!.x + name!.width).toBeGreaterThan(quote!.x + quote!.width * 0.75)
    expect(ask!.y).toBeGreaterThan(name!.y + name!.height - 1)
    expect(button!.y).toBeGreaterThan(ask!.y + ask!.height - 1)
    expect(Math.abs(button!.x - quote!.x)).toBeLessThanOrEqual(1)
    expect(button!.height).toBeGreaterThan(50)
    // The large star stands at the right, opens GitHub, and fills under the pointer and with focus.
    expect(big!.x).toBeGreaterThan(button!.x + button!.width)
    await expect(words.locator('.big-star')).toHaveAttribute('href', 'https://github.com/zentala/pTTY')
    const fill = () => words.locator('.big-star svg').evaluate((svg) => getComputedStyle(svg).fill)
    expect(await fill()).toBe('rgba(255, 184, 0, 0)')
    await words.locator('.big-star').hover()
    expect(await fill()).toBe('rgb(255, 184, 0)')
    await page.mouse.move(0, 0)
    await words.locator('[data-star]').focus()
    await page.keyboard.press('Tab')
    await expect(words.locator('.big-star')).toBeFocused()
    expect(await fill()).toBe('rgb(255, 184, 0)')
    const next = page.locator('main > :last-child')
    for (const path of PAGES.slice(1)) await expect(next.locator(`a.card[href='${path}']`)).toBeVisible()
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
