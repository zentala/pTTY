/** What the pages share: the two groups of the header, the colour switch in its fixed frame, the star, the credits, and the word "reset". */
import { expect, test, type Page } from '@playwright/test'
import { KIT, PAGES } from './site'

const REPO = 'https://github.com/zentala/pTTY'
const STAR = 'rgb(255, 184, 0)'
const THEMES = ['system', 'light', 'dark'] as const
/** Longer than the longest transition of a button. */
const SETTLE_MS = 250
const CREDITS = [
  ['Żentała Agency', 'https://zentala.agency'],
  ['DevStage', 'https://devstage.io'],
] as const

/** The box of the colour switch and of each of its buttons, to a hundredth of a pixel. */
const frame = (page: Page) =>
  page.locator('body > header .theme').evaluate((group) =>
    [group, ...group.querySelectorAll('.button')].map((part) => {
      const box = part.getBoundingClientRect()
      return [box.x, box.y, box.width, box.height].map((value) => Math.round(value * 100) / 100).join(' ')
    }),
  )
const look = (page: Page, theme: string) =>
  page.locator(`body > header [data-theme-set='${theme}']`).evaluate((button) => {
    const style = getComputedStyle(button)
    return { moved: style.translate !== 'none', inner: style.boxShadow.includes('inset') }
  })

test.describe('the header', () => {
  test.beforeEach(async ({ page }) => {
    await page.goto('/')
  })

  test('GitHub and its star are one group, and the colours stand at the far right', async ({ page }) => {
    const repo = page.locator('body > header .repo.joined')
    await expect(repo.locator('.button')).toHaveCount(2)
    await expect(repo.locator('.button')).toHaveText(['GitHub', 'Star'])
    for (const button of await repo.locator('.button').all()) await expect(button).toHaveAttribute('href', REPO)
    const [github, star] = await Promise.all([repo.locator('.github').boundingBox(), repo.locator('[data-star]').boundingBox()])
    // Joined: no gap, the two share one line.
    expect(Math.abs(star!.x - (github!.x + github!.width))).toBeLessThanOrEqual(1.5)
    expect(star!.y).toBe(github!.y)
    const edges = await page.locator('body > header').evaluate((header) => {
      const right = (selector: string) => header.querySelector(selector)!.getBoundingClientRect().right
      return { theme: right('.theme'), repo: right('.repo'), most: Math.max(...[...header.querySelectorAll('a, button')].map((part) => part.getBoundingClientRect().right)) }
    })
    expect(edges.theme).toBeGreaterThan(edges.repo)
    expect(edges.theme).toBe(edges.most)
  })

  test('the star is yellow before anybody points at it', async ({ page }) => {
    const icon = page.locator('body > header [data-star] .icon-star')
    expect(await icon.evaluate((svg) => [getComputedStyle(svg).fill, getComputedStyle(svg).color])).toEqual([STAR, STAR])
  })

  test('the chosen colour lies lower inside a frame that does not move', async ({ page }) => {
    const seen: string[][] = []
    for (const theme of THEMES) {
      await page.locator(`body > header [data-theme-set='${theme}']`).click()
      await page.mouse.move(0, 0)
      await page.waitForTimeout(SETTLE_MS)
      seen.push(await frame(page))
      for (const other of THEMES) expect(await look(page, other), `${other} while ${theme} is chosen`).toEqual({ moved: false, inner: other === theme })
    }
    expect(seen[1]).toEqual(seen[0])
    expect(seen[2]).toEqual(seen[0])
    // A finger on another button: that one goes down the same way, and still nothing moves.
    await page.locator("body > header [data-theme-set='light']").hover()
    await page.mouse.down()
    await page.waitForTimeout(SETTLE_MS)
    expect(await frame(page)).toEqual(seen[0])
    expect(await look(page, 'light')).toEqual({ moved: false, inner: true })
    await page.mouse.up()
  })
})

test.describe('the star', () => {
  test('under the pointer the star of "Star on GitHub" and its line are one yellow shape', async ({ page }) => {
    await page.emulateMedia({ reducedMotion: 'reduce' })
    await page.goto('/')
    const button = page.locator('main .words [data-star]')
    const colours = () => button.locator('.icon-star').evaluate((svg) => [getComputedStyle(svg).fill, getComputedStyle(svg).color])
    expect(await colours()).not.toContain(STAR)
    await button.hover()
    await expect.poll(colours).toEqual([STAR, STAR])
  })

  test('the page of components shows both ways and names the one in use', async ({ page }) => {
    await page.goto(KIT)
    await expect(page.locator("[data-star-way='icon'] .button").first()).toBeVisible()
    await expect(page.locator("[data-star-way='button'] .button").first()).toBeVisible()
    await expect(page.locator("[data-star-way='button'] .used")).toHaveCount(0)
    await expect(page.locator("[data-star-way='icon'] h3").first()).toContainText('The star turns yellow')
    await expect(page.locator("[data-star-way='icon'] .used").first()).toHaveText('used on this site')
  })

  test('a huge faint star lies behind the words and takes no click', async ({ page, viewport }) => {
    await page.goto('/')
    const sky = page.locator('main .words .sky')
    const box = await sky.locator('svg').boundingBox()
    expect(box!.width).toBeGreaterThan(viewport!.width)
    const style = await sky.evaluate((star) => ({ events: getComputedStyle(star).pointerEvents, opacity: Number(getComputedStyle(star).opacity) }))
    expect(style.events).toBe('none')
    expect(style.opacity).toBeLessThanOrEqual(0.15)
    await page.locator('main .words .big-star').click({ trial: true })
    await page.locator('main .words [data-star]').click({ trial: true })
  })
})

test('a card that is a link has a quieter line at rest than under the pointer', async ({ page }) => {
  await page.emulateMedia({ reducedMotion: 'reduce' })
  await page.goto('/')
  const card = page.locator('main > :last-child a.card').first()
  const line = () => card.evaluate((link) => getComputedStyle(link).borderTopColor)
  await page.mouse.move(0, 0)
  const rest = await line()
  await card.hover()
  await expect.poll(line).not.toBe(rest)
  // At rest the line is partly transparent: the browser reports that as rgba or as a colour with an alpha.
  expect(rest).toMatch(/rgba\(|\/ 0?\.\d/)
})

for (const path of PAGES) {
  test(`${path} names who made it, with plain links, and never says "Empty it"`, async ({ page }) => {
    await page.goto(path)
    const made = page.locator('body > footer .made')
    await expect(made).toHaveText('pTTY is short for persistent TTY. Made by Żentała Agency and DevStage')
    for (const [i, [name, href]] of CREDITS.entries()) {
      const link = made.locator('a').nth(i)
      await expect(link).toHaveText(name)
      await expect(link).toHaveAttribute('href', href)
      expect(await link.getAttribute('rel'), `${name}: a link search engines follow`).toBeNull()
    }
    const text = await page.locator('body').evaluate((body) => body.textContent!)
    expect(text).not.toMatch(/Empty (it|this console)/i)
    await expect(page.locator('[id="empty"]')).toHaveCount(0)
  })
}

test('the words are signed by a person and a company, each with its link', async ({ page }) => {
  await page.goto('/')
  const links = page.locator('main .words figcaption a')
  await expect(links).toHaveText(['Paweł Żentała', 'Żentała Agency'])
  await expect(links.nth(0)).toHaveAttribute('href', 'https://www.linkedin.com/in/zentala')
  await expect(links.nth(1)).toHaveAttribute('href', 'https://zentala.agency')
})

test('"Compare" opens with what pTTY takes the place of', async ({ page }) => {
  await page.goto('/compare/')
  await expect(page.locator('main p').first()).toContainText('pTTY takes the place of your plain ssh server. It still connects over SSH, and the table shows what you gain.')
})

test('after exit the picture shows only that the console keeps running and how to come back', async ({ page }) => {
  await page.goto('/use/')
  const rows = (await page.locator('#leave .terminal').innerText()).split('\n').filter((row) => row.trim())
  expect(rows).toHaveLength(4)
  expect(rows[0]).toContain('ssh -t server ptty')
  expect(rows[3]).toMatch(/^you@laptop:~\$\s*$/)
  expect(rows[1]).toContain('Console 3 keeps running on this server.')
  expect(rows[2]).toContain('Come back:')
  expect(rows.join('\n')).not.toMatch(/reset|empty/i)
  await expect(page.locator('#leave a')).toHaveCount(0)
})

test('"reset" is the word, on "Use" and for agents', async ({ page }) => {
  await page.goto('/use/')
  await expect(page.locator('#keys')).toContainText(/Reset this console\.\s*It asks first\. Then the program there ends and a new shell starts\./)
  await page.goto('/agents/')
  await expect(page.locator('main')).toContainText('Reset console 5: its program ends, a new shell starts.')
})
