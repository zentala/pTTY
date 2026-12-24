/** What a search engine and a feed read: every page has its own words and one picture that exists. */
import { expect, test } from '@playwright/test'
import { PAGES } from './site'

const SITE = 'https://ptty.labs.zentala.agency'

for (const path of PAGES) {
  test(`${path} can be shared: title, description, address and picture`, async ({ page, request }) => {
    await page.goto(path)
    const meta = (name: string) => page.locator(`meta[property='${name}'], meta[name='${name}']`).getAttribute('content')
    expect(await meta('og:title')).toBe(await page.title())
    expect((await page.title()).length).toBeLessThanOrEqual(60)
    expect(await meta('og:description')).toBe(await meta('description'))
    expect(await meta('og:url')).toBe(SITE + path)
    expect(await meta('twitter:card')).toBe('summary_large_image')
    expect((await meta('og:image:alt'))!.length).toBeGreaterThan(20)
    const picture = (await meta('og:image'))!
    expect(picture.startsWith(`${SITE}/`)).toBe(true)
    const file = await (await request.get(picture.slice(SITE.length))).body()
    // The size of a PNG stands in its header.
    expect([file.readUInt32BE(16), file.readUInt32BE(20)].map(String)).toEqual([await meta('og:image:width'), await meta('og:image:height')])
    await expect(page.locator('h1')).toHaveCount(1)
    await expect(page.locator('meta[name=robots]')).toHaveCount(0)
  })
}
