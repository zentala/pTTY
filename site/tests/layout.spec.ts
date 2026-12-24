/** Geometry that broke once: order, cut text, uneven rows, colours that swallow each other. */
import { readFileSync } from 'node:fs'
import { expect, test, type Page } from '@playwright/test'
import { heights, overflow, PAGES } from './site'

const WIDTHS = [360, 390, 768, 1280, 1920]
const SMALLEST_PX = 11
const SMALLEST_PHONE_PX = 320
/** 48 columns on the narrowest phone. */
const SMALLEST_NARROW_PX = 10
const HASHED = /\.[\w-]{8}\.woff2$/
/** The container: 76rem of content and an edge of at most 2rem on each side. */
const WIDEST_REM = 76 + 2 * 2
const ONE_LINE_FROM = 1280

const calm = async (page: Page, path: string) => {
  await page.emulateMedia({ reducedMotion: 'reduce' })
  await page.goto(path, { waitUntil: 'networkidle' })
}
/** Text of every word, inside `selector`, that the browser broke over two lines. */
const brokenWords = (page: Page, selector: string) =>
  page.locator(selector).evaluateAll((all) =>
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
/** The lines of a command as the visitor sees them, top to bottom. */
const visualLines = (page: Page, selector: string) =>
  page.locator(selector).evaluate((pre) => {
    const lines = new Map<number, string>()
    for (const part of pre.querySelectorAll('.part')) {
      const top = Math.round(part.getBoundingClientRect().top)
      lines.set(top, (lines.get(top) ?? '') + part.textContent)
    }
    return [...lines.values()].map((line) => line.trim())
  })

for (const path of PAGES) {
  test(`${path} does not scroll sideways on the smallest phone`, async ({ page }) => {
    await page.setViewportSize({ width: SMALLEST_PHONE_PX, height: 640 })
    await calm(page, path)
    expect(await overflow(page)).toBeLessThanOrEqual(0)
  })
}

for (const width of WIDTHS) {
  test.describe(`${width} px`, () => {
    test.use({ viewport: { width, height: 900 } })

    for (const path of PAGES) {
      test(`${path} fits, in one container, with no command cut`, async ({ page }) => {
        await calm(page, path)
        expect(await overflow(page)).toBeLessThanOrEqual(0)
        const widest = await page.locator('.wide').evaluateAll((all) => Math.max(...all.map((e) => e.getBoundingClientRect().width)))
        const rem = await page.evaluate(() => parseFloat(getComputedStyle(document.documentElement).fontSize))
        expect(widest).toBeLessThanOrEqual(WIDEST_REM * rem)
        const cut = await page.locator('.command pre, main pre:not(.scrolls):not([role=img])').evaluateAll((all) =>
          all.filter((pre) => pre.scrollWidth > pre.clientWidth).map((pre) => pre.textContent!.slice(0, 40)),
        )
        expect(cut).toEqual([])
        expect(await brokenWords(page, '.command code')).toEqual([])
        expect(await heights(page, 'body > header .tools > *')).toHaveLength(1)
        const sizes = await page.locator('.terminal:visible pre').evaluateAll((all) => all.map((pre) => parseFloat(getComputedStyle(pre).fontSize)))
        const smallest = width < 390 ? SMALLEST_NARROW_PX : SMALLEST_PX
        expect(Math.min(smallest, ...sizes)).toBeGreaterThanOrEqual(smallest)
      })
    }

    test('all five steps of the demo stay in the container, whichever is open', async ({ page }) => {
      await calm(page, '/')
      const circles = page.locator('.steps .step')
      for (let step = 0; step < 5; step++) {
        await circles.nth(step).click()
        const past = await page.locator('.steps').evaluate((list) => {
          const edge = list.getBoundingClientRect().right
          return Math.max(...[...list.querySelectorAll('.n, .name')].map((e) => e.getBoundingClientRect().right - edge))
        })
        expect(past).toBeLessThanOrEqual(0.5)
      }
    })

    for (const path of ['/', '/install/', '/agents/']) {
      test(`${path}: Copy is the right end of its command, as tall as the box`, async ({ page }) => {
        await calm(page, path)
        const boxes = await page.locator('.command .box').evaluateAll((all) =>
          all.map((box) => {
            const [button, pre] = [box.querySelector('.button')!, box.querySelector('pre')!]
            const [outer, inner, line] = [box, button, pre].map((element) => element.getBoundingClientRect())
            const px = (element: Element) => parseFloat(getComputedStyle(element).borderTopRightRadius)
            return {
              text: pre.textContent!.slice(0, 24),
              colour: getComputedStyle(button).backgroundColor,
              right: Math.round(outer!.right - inner!.right),
              top: Math.round(inner!.top - outer!.top),
              corner: Math.round(px(box) - px(button)),
              beside: inner!.left >= line!.right - 0.5,
              short: Math.round(outer!.bottom - inner!.bottom),
              icon: button.querySelectorAll('svg.icon').length,
            }
          }),
        )
        expect(boxes.length).toBeGreaterThan(0)
        expect(new Set(boxes.map((box) => box.colour)).size).toBe(1)
        for (const box of boxes) {
          expect({ right: box.right, top: box.top, corner: box.corner }, box.text).toEqual({ right: 0, top: 0, corner: 0 })
          expect(box.beside, `${box.text}: the button stands beside the line`).toBe(true)
          expect(box.short, `${box.text}: no black under the button`).toBeLessThanOrEqual(1)
          expect(box.icon).toBeGreaterThan(0)
        }
      })
    }

    for (const path of ['/', '/install/']) {
      test(`${path}: the install command is one line, or breaks between its parts`, async ({ page }) => {
        await calm(page, path)
        const lines = await visualLines(page, '.command pre >> nth=0')
        expect(lines.join(' ').replaceAll('/ ', '/')).toBe('curl -fsSL https://raw.githubusercontent.com/zentala/pTTY/main/install.sh | bash')
        if (width >= ONE_LINE_FROM) expect(lines).toHaveLength(1)
        for (const line of lines) expect(line).not.toMatch(/^[/|]?$/)
        expect(lines.at(-1)).toMatch(/bash$/)
      })
    }

    test('a shell command starts with a drawn $ that nobody can select or copy', async ({ page }) => {
      await calm(page, '/install/')
      const lines = await page.locator('.command.prompt code').evaluateAll((all) =>
        all.map((code) => {
          const drawn = getComputedStyle(code, '::before')
          return { drawn: drawn.content, select: drawn.userSelect, text: code.textContent! }
        }),
      )
      expect(lines.length).toBeGreaterThan(3)
      for (const line of lines) {
        expect(line.drawn).toBe('"$ "')
        expect(line.select).toBe('none')
        expect(line.text).not.toContain('$')
      }
      await calm(page, '/agents/')
      expect(await page.locator('.command.prompt').count(), 'a line for an agent is not a shell line').toBe(0)
    })

    test('no command in a sentence leaves its line', async ({ page }) => {
      await calm(page, '/install/')
      for (const setting of await page.locator('#settings summary').all()) await setting.click()
      const past = await page.locator('#settings li code').evaluateAll((all) =>
        all.map((code) => code.getBoundingClientRect().right - code.closest('li')!.getBoundingClientRect().right),
      )
      expect(past.length).toBeGreaterThan(3)
      expect(Math.max(...past)).toBeLessThanOrEqual(0.5)
    })

    test('the install steps read from top to bottom', async ({ page }) => {
      await calm(page, '/install/')
      const boxes = await page.locator('.steps > li').evaluateAll((all) => all.map((li) => li.getBoundingClientRect()))
      expect(boxes).toHaveLength(3)
      for (const [i, box] of boxes.entries()) if (i > 0) expect(box.top).toBeGreaterThanOrEqual(boxes[i - 1]!.bottom)
    })

    test('a heading that takes two lines keeps its icon on the first', async ({ page }) => {
      await calm(page, '/agents/')
      const below = await page.locator(':is(h2, h3).with-icon').evaluateAll((all) =>
        all.map((heading) => {
          const icon = heading.querySelector('.icon')!.getBoundingClientRect()
          const line = parseFloat(getComputedStyle(heading).lineHeight)
          return Math.round(icon.bottom - heading.getBoundingClientRect().top - line)
        }),
      )
      expect(below.length).toBeGreaterThan(3)
      expect(Math.max(...below)).toBeLessThanOrEqual(3)
    })

    test('the control bar is one tidy row: equal heights, an icon in every button', async ({ page }) => {
      await page.goto('/use/', { waitUntil: 'networkidle' })
      expect(await heights(page, '.controls > .button')).toHaveLength(1)
      const row = await page.locator('.controls > :visible').evaluateAll((all) =>
        all.map((item) => {
          const box = item.getBoundingClientRect()
          return { middle: Math.round((box.top + box.bottom) / 2), height: Math.round(box.height) }
        }),
      )
      // Items in one row share a middle line, whatever their height: that is how unequal ones are found.
      for (const middle of new Set(row.map((item) => item.middle))) {
        expect(new Set(row.filter((item) => item.middle === middle).map((item) => item.height)).size, `row at ${middle}`).toBe(1)
      }
      for (const button of await page.locator('.controls > .button').all()) {
        await expect(button.locator('.icon:visible')).toHaveCount(1)
        await expect(button).toHaveText(/\w/)
      }
      await expect(page.locator('.controls .hint .key')).toHaveText(['2'])
      expect(await heights(page, '.keys button:nth-of-type(-n + 4)')).toHaveLength(1)
    })

    test('the amber tab stands on the dark bar', async ({ page }) => {
      await calm(page, '/use/')
      const gaps = await page.locator(`dl [data-state='needs-you']`).evaluate((tab) => {
        const [inner, outer] = [tab.getBoundingClientRect(), tab.parentElement!.getBoundingClientRect()]
        return { top: inner.top - outer.top, bottom: outer.bottom - inner.bottom, colour: getComputedStyle(tab.parentElement!).backgroundColor }
      })
      expect(gaps.top).toBeGreaterThanOrEqual(6)
      expect(gaps.bottom).toBeGreaterThanOrEqual(6)
      expect(gaps.colour).toBe('rgb(28, 28, 28)')
    })

    test('the phone ends below its status bar', async ({ page }) => {
      await calm(page, '/use/')
      const spare = await page.locator('.glass').evaluate((glass) => {
        const bar = glass.querySelector('.bar')!
        return glass.getBoundingClientRect().bottom - bar.getBoundingClientRect().bottom
      })
      expect(spare).toBeLessThan(32)
    })

    test('the comparison is a table of three products, each with a logo and a value in every cell', async ({ page }) => {
      await calm(page, '/compare/')
      const heads = page.locator('thead th[scope=col]')
      await expect(heads.locator('.name')).toHaveText(['plain SSH', 'pTTY', 'Herdr TUI'], { useInnerText: false })
      expect(await heads.evaluateAll((all) => all.map((head) => head.querySelectorAll('svg.icon, img').length))).toEqual([1, 1, 1])
      const rows = page.locator('tbody tr:not(.group)')
      expect(await rows.count()).toBeGreaterThan(8)
      const cells = await rows.evaluateAll((all) => all.map((row) => [...row.querySelectorAll('td')].map((cell) => cell.querySelectorAll('strong').length)))
      expect(cells.filter((row) => row.join() !== '1,1,1')).toEqual([])
      const widest = await page.locator('tbody td').evaluateAll((all) => Math.max(...all.map((cell) => cell.getBoundingClientRect().right)))
      expect(widest).toBeLessThanOrEqual(width)
      await expect(page.locator('main')).toContainText('Size on the server')
      await expect(page.locator('main')).toContainText('belong to Herdr, Inc.')
    })
  })
}

test('every heading has an icon or the number of its step, or is the title of its page', async ({ page }) => {
  for (const path of PAGES) {
    await page.goto(path)
    const bare = await page
      .locator('main h2:not(.hidden)')
      .evaluateAll((all) => all.filter((heading) => !heading.querySelector('svg.icon') && !heading.closest('.choose, ol.steps')).map((heading) => heading.textContent))
    expect(bare, path).toEqual([])
  }
})

test('a file that is cached for a year has a hash in its name', async ({ page }) => {
  await page.goto('/use/', { waitUntil: 'networkidle' })
  const fonts = await page.evaluate(() => performance.getEntriesByType('resource').map((entry) => entry.name).filter((name) => name.endsWith('.woff2')))
  expect(fonts.length).toBeGreaterThan(0)
  for (const font of fonts) expect(font).toMatch(HASHED)
  const headers = readFileSync(new URL('../public/_headers', import.meta.url), 'utf8')
  const forever = headers.split(/\n(?=\/)/).filter((block) => block.includes('immutable')).map((block) => block.split('\n')[0])
  expect(forever).toEqual(['/_astro/*'])
})
