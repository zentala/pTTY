/** Clean ground and level edges: words never stand on a large icon, and the two boxes of the demo end on one line. */
import { expect, test } from '@playwright/test'
import { PAGES } from './site'

const WIDTHS = [360, 390, 768, 1280, 1920]
/** From this width the terminal and the server stand side by side. */
const SIDE_BY_SIDE = [1280, 1920]
const LEVEL_PX = 2

for (const width of WIDTHS) {
  test.describe(`${width} px`, () => {
    test.use({ viewport: { width, height: 900 } })

    test('no word of a card stands on its large icon', async ({ page }) => {
      for (const path of PAGES) {
        await page.goto(path)
        const covered = await page.locator('a.card:has(.card-ghost)').evaluateAll((cards) =>
          cards.flatMap((card) => {
            const icon = card.querySelector('.card-ghost .icon')!.getBoundingClientRect()
            const texts = document.createTreeWalker(card, NodeFilter.SHOW_TEXT)
            const onIcon: string[] = []
            while (texts.nextNode()) {
              const range = document.createRange()
              range.selectNodeContents(texts.currentNode)
              const lines = [...range.getClientRects()].filter((line) => line.width > 0)
              if (lines.some((line) => line.right > icon.left && line.left < icon.right && line.bottom > icon.top && line.top < icon.bottom))
                onIcon.push(texts.currentNode.textContent!.trim())
            }
            return onIcon
          }),
        )
        expect(covered, path).toEqual([])
      }
    })
  })
}

for (const width of SIDE_BY_SIDE) {
  test(`at ${width} px the terminal and the server box end on one line`, async ({ page, viewport }) => {
    test.skip(viewport!.width < 1000, 'the same for both colour themes; one project is enough')
    await page.setViewportSize({ width, height: 900 })
    await page.emulateMedia({ reducedMotion: 'reduce' })
    await page.goto('/', { waitUntil: 'networkidle' })
    const bottom = (selector: string) => page.locator(`${selector}:visible`).first().evaluate((box) => box.getBoundingClientRect().bottom)
    expect(Math.abs((await bottom('.laptop .window')) - (await bottom('.server .box')))).toBeLessThanOrEqual(LEVEL_PX)
  })
}
