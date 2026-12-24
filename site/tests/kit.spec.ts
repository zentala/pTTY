/** The kit page, and what it promises: one look for every control on every page. */
import AxeBuilder from '@axe-core/playwright'
import { expect, test } from '@playwright/test'
import { ASLEEP_TAB, KIT, PAGES, overflow } from './site'

const PARTS = ['Button', 'Card', 'Command', 'CommandList', 'AgentLine', 'Transport', 'Logo', 'Icon', 'Key', 'Chord', 'TerminalWindow', 'StatusBar', 'Tab', 'Band']
const BUTTON_PX = 47
/** The one main action of a band is a size larger. */
const LARGE = '.button.large'
const RADIUS = '6px'
const DRAWN = "[data-look]:not([data-look='rest'])"
/** Joined buttons (the colour switch, the controls of the demo) share their inner edges. */
const JOINED = '.joined > .button'

test('the kit shows every part on a light and on a dark ground', async ({ page }) => {
  const problems: string[] = []
  page.on('console', (message) => message.type() === 'error' && problems.push(message.text()))
  page.on('pageerror', (error) => problems.push(error.message))
  await page.goto(KIT, { waitUntil: 'networkidle' })
  await expect(page.locator('main h2')).toHaveText(PARTS)
  expect(problems).toEqual([])
  const grounds = await page.locator('#button .side').evaluateAll((sides) => sides.map((side) => getComputedStyle(side).backgroundColor))
  expect(grounds).toEqual(['rgb(217, 217, 212)', 'rgb(30, 32, 34)'])
  const buttons = await page.locator('#button .side').evaluateAll((sides) => sides.map((side) => getComputedStyle(side.querySelector('.button')!).backgroundColor))
  expect(new Set(buttons).size).toBe(2)
})

test('the kit is no wider than its window', async ({ page }) => {
  await page.goto(KIT, { waitUntil: 'networkidle' })
  expect(await overflow(page)).toBeLessThanOrEqual(0)
})

test('the kit is internal: no search engine, no menu, no sitemap', async ({ page, request }) => {
  await page.goto(KIT)
  await expect(page.locator('meta[name=robots]')).toHaveAttribute('content', 'noindex')
  for (const path of PAGES) {
    await page.goto(path)
    await expect(page.locator(`a[href='${KIT}']`)).toHaveCount(0)
  }
  expect(await (await request.get('/sitemap.xml')).text()).not.toContain(KIT)
})

test('the kit has no accessibility violations', async ({ page }) => {
  await page.goto(KIT, { waitUntil: 'networkidle' })
  // The specimens marked data-look are pictures of a state; a disabled control has no contrast to keep.
  const { violations } = await new AxeBuilder({ page }).exclude('[data-look]').exclude(ASLEEP_TAB).analyze()
  expect(violations.map((v) => `${v.id}: ${v.nodes.map((n) => n.target).join(' | ')}`)).toEqual([])
})

for (const path of [...PAGES, KIT]) {
  test(`${path}: every button has one height, one border and one radius`, async ({ page }) => {
    await page.emulateMedia({ reducedMotion: 'reduce' })
    await page.goto(path, { waitUntil: 'networkidle' })
    const looks = await page.locator(`.button:not(${LARGE}):visible`).evaluateAll(
      (all, joined) =>
        all.map((button) => {
          const style = getComputedStyle(button)
          const radii = [style.borderTopLeftRadius, style.borderTopRightRadius, style.borderBottomRightRadius, style.borderBottomLeftRadius]
          return {
            height: Math.round(button.getBoundingClientRect().height),
            // Beside a command of two lines Copy is as tall as its box (layout.spec.ts).
            copy: button.closest('.command') !== null,
            border: style.borderTopWidth,
            radius: button.matches(joined) ? 'joined' : [...new Set(radii)].join(),
            text: button.textContent!.trim().slice(0, 24),
          }
        }),
      JOINED,
    )
    expect(looks.length).toBeGreaterThan(3)
    expect(looks.filter((look) => (look.copy ? look.height < BUTTON_PX : look.height !== BUTTON_PX) || look.border !== '1px' || !['joined', RADIUS].includes(look.radius))).toEqual([])
    const large = await page.locator(`${LARGE}:visible`).evaluateAll((all) => all.map((button) => Math.round(button.getBoundingClientRect().height)))
    expect(large.length).toBeLessThanOrEqual(path === KIT ? 6 : 1)
    for (const height of large) expect(height).toBeGreaterThan(BUTTON_PX)
  })

  test(`${path}: no control answers the pointer with a cyan border`, async ({ page }) => {
    await page.goto(path, { waitUntil: 'networkidle' })
    const CYAN = 'rgb(0, 175, 255)'
    // A specimen that is drawn in one state stays in it.
    const shown = page.locator(`.button:visible:not(:disabled):not(${DRAWN}), a.card:visible:not(${DRAWN})`)
    const count = Math.min(await shown.count(), 12)
    for (let i = 0; i < count; i++) {
      const control = shown.nth(i)
      const ground = () => control.evaluate((element) => getComputedStyle(element).backgroundColor)
      const before = await ground()
      const name = (await control.innerText()) || (await control.getAttribute('title')) || ''
      await control.hover()
      // The tone changes over a few frames.
      if ((await control.getAttribute('aria-pressed')) !== 'true') await expect.poll(ground, `the whole body of "${name}" answers`).not.toBe(before)
      expect(await control.evaluate((element) => getComputedStyle(element).borderTopColor), name).not.toBe(CYAN)
    }
  })

  test(`${path}: sentences write SSH in capitals`, async ({ page }) => {
    await page.goto(path)
    const lower = await page.locator('body').evaluate((body) => {
      const walker = document.createTreeWalker(body, NodeFilter.SHOW_TEXT)
      const found: string[] = []
      while (walker.nextNode()) {
        const parent = walker.currentNode.parentElement!
        if (parent.closest('code, pre, kbd, script, style')) continue
        if (/\bssh\b/.test(walker.currentNode.textContent!)) found.push(walker.currentNode.textContent!.trim())
      }
      return found
    })
    expect(lower).toEqual([])
  })
}
