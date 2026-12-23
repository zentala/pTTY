/** Geometry that broke once: order, cut text, colours that swallow each other. */
import { readFileSync } from 'node:fs'
import { expect, test } from '@playwright/test'

const WIDTHS = [390, 768, 1280, 1920]
const SMALLEST_PX = 11
const HASHED = /\.[\w-]{8}\.woff2$/

test.beforeEach(async ({ page }) => {
  await page.emulateMedia({ reducedMotion: 'reduce' })
  await page.goto('/', { waitUntil: 'networkidle' })
})

for (const width of WIDTHS) {
  test.describe(`${width} px`, () => {
    test.use({ viewport: { width, height: 900 } })

    test('the install steps read from top to bottom', async ({ page }) => {
      const tops = await page.locator('#install li').evaluateAll((all) => all.map((li) => li.getBoundingClientRect().top))
      const bottoms = await page.locator('#install li').evaluateAll((all) => all.map((li) => li.getBoundingClientRect().bottom))
      expect(tops[1]).toBeGreaterThanOrEqual(bottoms[0]!)
      expect(tops[2]).toBeGreaterThanOrEqual(bottoms[1]!)
    })

    test('no command is cut, and wide output shows that it scrolls', async ({ page }) => {
      const cut = await page.locator('.command pre, #agents pre:not(.scrolls)').evaluateAll((all) =>
        all.filter((pre) => pre.scrollWidth > pre.clientWidth).map((pre) => pre.textContent!.slice(0, 40)),
      )
      expect(cut).toEqual([])
      await expect(page.locator('#agents pre.scrolls')).toHaveCSS('background-attachment', /local, .*scroll/)
    })

    test('the address of the installer breaks only after a slash', async ({ page }) => {
      const broken = await page.locator('.command code').evaluateAll((all) =>
        all.flatMap((code) => {
          const walker = document.createTreeWalker(code, NodeFilter.SHOW_TEXT)
          const bad: string[] = []
          while (walker.nextNode()) {
            const text = walker.currentNode.textContent!
            for (const match of text.matchAll(/\S+/g)) {
              const range = document.createRange()
              range.setStart(walker.currentNode, match.index)
              range.setEnd(walker.currentNode, match.index + match[0].length)
              if (range.getClientRects().length > 1) bad.push(match[0])
            }
          }
          return bad
        }),
      )
      expect(broken).toEqual([])
    })

    test('terminal text stays readable', async ({ page }) => {
      const sizes = await page
        .locator('.terminal:visible pre')
        .evaluateAll((all) => all.map((pre) => parseFloat(getComputedStyle(pre).fontSize)))
      expect(Math.min(...sizes)).toBeGreaterThanOrEqual(SMALLEST_PX)
    })

    test('the amber tab stands on the dark bar', async ({ page }) => {
      const gaps = await page.locator(`dl [data-state='needs-you']`).evaluate((tab) => {
        const [inner, outer] = [tab.getBoundingClientRect(), tab.parentElement!.getBoundingClientRect()]
        return {
          top: inner.top - outer.top,
          bottom: outer.bottom - inner.bottom,
          colour: getComputedStyle(tab.parentElement!).backgroundColor,
        }
      })
      expect(gaps.top).toBeGreaterThanOrEqual(6)
      expect(gaps.bottom).toBeGreaterThanOrEqual(6)
      expect(gaps.colour).toBe('rgb(28, 28, 28)')
    })

    test('the phone ends below its status bar', async ({ page }) => {
      const spare = await page.locator('.glass').evaluate((glass) => {
        const bar = glass.querySelector('.bar')!
        return glass.getBoundingClientRect().bottom - bar.getBoundingClientRect().bottom
      })
      expect(spare).toBeLessThan(32)
    })
  })
}

test('amber appears in the timeline nowhere', async ({ page }) => {
  const fills = await page.locator('#drop svg text').evaluateAll((all) => all.map((text) => getComputedStyle(text).fill))
  expect(fills).not.toContain('rgb(255, 175, 0)')
})

test('a file that is cached for a year has a hash in its name', async ({ page }) => {
  const fonts = await page.evaluate(() => performance.getEntriesByType('resource').map((entry) => entry.name).filter((name) => name.endsWith('.woff2')))
  expect(fonts.length).toBeGreaterThan(0)
  for (const font of fonts) expect(font).toMatch(HASHED)
  const headers = readFileSync(new URL('../public/_headers', import.meta.url), 'utf8')
  const forever = headers.split(/\n(?=\/)/).filter((block) => block.includes('immutable')).map((block) => block.split('\n')[0])
  expect(forever).toEqual(['/_astro/*'])
})
