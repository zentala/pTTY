/** The kit page, and what it promises: one look for every control on every page. */
import AxeBuilder from '@axe-core/playwright'
import { expect, test } from '@playwright/test'
import { ASLEEP_TAB, KIT, PAGES } from './site'

const PARTS = ['Button', 'Card', 'Command', 'AgentLine', 'Logo', 'Icon', 'Key', 'Chord', 'TerminalWindow', 'StatusBar', 'Tab', 'Band']
const BUTTON_PX = 47
const RADIUS = '6px'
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
    const looks = await page.locator('.button:visible').evaluateAll(
      (all, joined) =>
        all.map((button) => {
          const style = getComputedStyle(button)
          const radii = [style.borderTopLeftRadius, style.borderTopRightRadius, style.borderBottomRightRadius, style.borderBottomLeftRadius]
          return {
            height: Math.round(button.getBoundingClientRect().height),
            border: style.borderTopWidth,
            radius: button.matches(joined) ? 'joined' : [...new Set(radii)].join(),
            text: button.textContent!.trim().slice(0, 24),
          }
        }),
      JOINED,
    )
    expect(looks.length).toBeGreaterThan(3)
    expect(looks.filter((look) => look.height !== BUTTON_PX || look.border !== '1px' || !['joined', RADIUS].includes(look.radius))).toEqual([])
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
