/** Every page as a document: clean, self-contained, readable, light, and linked to the others. */
import { execFileSync } from 'node:child_process'
import { existsSync, readFileSync } from 'node:fs'
import { fileURLToPath } from 'node:url'
import AxeBuilder from '@axe-core/playwright'
import { expect, test } from '@playwright/test'
import { ASLEEP_TAB, overflow, PAGES } from './site'

const REPO_ROOT = fileURLToPath(new URL('../..', import.meta.url))
const MAX_BYTES = 1_000_000
const RECORDING = /\/(screens|stage)-\d+\.json$/
const REPO_FILE = /(?:\/blob\/main\/|raw\.githubusercontent\.com\/zentala\/pTTY\/main\/)([^#\s"'<]+)(?:#([^\s"'<]+))?/
/**
 * Files the pages link to that reach `main` only with the release that ships this site.
 * Until then their links answer 404 on GitHub. Take a file off the list once it is on `main`.
 */
const AFTER_RELEASE = ['docs/AGENTS.md', 'docs/install-for-agents.md', 'skills/ptty/SKILL.md']

/** Whether `main` on GitHub already has the file; undefined where git does not know `origin/main`. */
function onMain(path: string) {
  const git = (...args: string[]) => execFileSync('git', ['-C', REPO_ROOT, ...args], { stdio: 'pipe' })
  try {
    git('rev-parse', '--verify', '--quiet', 'origin/main')
  } catch {
    return undefined
  }
  try {
    git('cat-file', '-e', `origin/main:${path}`)
    return true
  } catch {
    return false
  }
}

/** The anchor GitHub gives a Markdown heading. */
const anchorOf = (heading: string) =>
  heading.toLowerCase().replace(/[^\w\s-]/g, '').trim().replace(/\s/g, '-')

for (const path of PAGES) {
  test.describe(path, () => {
    test('loads clean, asks no other host and fits the width', async ({ page, baseURL }) => {
      const problems: string[] = []
      let bytes = 0
      page.on('console', (message) => problems.push(`console ${message.type()}: ${message.text()}`))
      page.on('pageerror', (error) => problems.push(`error: ${error.message}`))
      page.on('requestfailed', (request) => problems.push(`failed: ${request.url()}`))
      page.on('response', async (response) => {
        if (response.status() >= 400) problems.push(`${response.status()}: ${response.url()}`)
        if (!response.url().startsWith(baseURL!)) problems.push(`foreign: ${response.url()}`)
        if (!RECORDING.test(response.url())) bytes += (await response.body()).length
      })
      await page.goto(path, { waitUntil: 'networkidle' })
      expect(await overflow(page)).toBeLessThanOrEqual(0)
      expect(problems).toEqual([])
      expect(bytes).toBeGreaterThan(0)
      expect(bytes).toBeLessThan(MAX_BYTES)
      expect(await page.context().cookies()).toEqual([])
    })

    test('has no accessibility violations', async ({ page }) => {
      await page.emulateMedia({ reducedMotion: 'reduce' })
      await page.goto(path, { waitUntil: 'networkidle' })
      const { violations } = await new AxeBuilder({ page }).exclude(ASLEEP_TAB).analyze()
      expect(violations.map((v) => `${v.id}: ${v.nodes.map((n) => n.target).join(' | ')}`)).toEqual([])
    })

    test('has one title, the shared header and footer, and marks itself in the menu', async ({ page }) => {
      await page.goto(path)
      await expect(page.locator('h1')).toHaveCount(1)
      await expect(page.locator('body > header nav a')).toHaveCount(PAGES.length - 1)
      await expect(page.locator('body > header [data-star]')).toBeVisible()
      await expect(page.locator('body > footer')).toContainText('No cookies, no tracking')
      const current = page.locator('body > header [aria-current="page"]')
      await expect(current).toHaveCount(1)
      await expect(current).toHaveAttribute('href', path)
    })

    test('every link has a target', async ({ page }) => {
      await page.goto(path)
      const links = await page.locator('a').evaluateAll((all) => all.map((a) => a.getAttribute('href')!))
      for (const link of links.filter((href) => href.startsWith('/'))) {
        const [target, anchor] = link.split('#')
        expect(PAGES, link).toContain(target)
        if (!anchor) continue
        await page.goto(target!)
        await expect(page.locator(`[id="${anchor}"]`), link).toHaveCount(1)
        await page.goto(path)
      }
      const text = await page.locator('body').evaluate((body) => body.innerHTML)
      for (const [, file, anchor] of text.matchAll(new RegExp(REPO_FILE, 'g'))) {
        expect(existsSync(REPO_ROOT + file), file).toBe(true)
        if (!anchor) continue
        const headings = readFileSync(REPO_ROOT + file, 'utf8').match(/^#+ .+$/gm)!.map((line) => anchorOf(line.replace(/^#+ /, '')))
        expect(headings, `${file}#${anchor}`).toContain(anchor)
      }
    })

    test.describe('without JavaScript', () => {
      test.use({ javaScriptEnabled: false })

      test('shows every heading and no dead control', async ({ page }) => {
        await page.goto(path)
        await expect(page.locator('h1')).toBeVisible()
        for (const heading of await page.locator('h2:not(.hidden)').all()) await expect(heading).toBeVisible()
        await expect(page.locator('.needs-js:visible')).toHaveCount(0)
        await expect(page.locator('body > header nav')).toBeVisible()
      })
    })
  })
}

test('titles and descriptions differ, and the sitemap lists every page', async ({ page, request }) => {
  const seen = { title: new Set<string>(), description: new Set<string>() }
  for (const path of PAGES) {
    await page.goto(path)
    const description = await page.locator('meta[name=description]').getAttribute('content')
    expect(description!.length, path).toBeGreaterThan(70)
    expect(description!.length, path).toBeLessThan(170)
    seen.title.add(await page.title())
    seen.description.add(description!)
    await expect(page.locator('link[rel=canonical]')).toHaveAttribute('href', new RegExp(`${path}$`))
  }
  expect(seen.title.size).toBe(PAGES.length)
  expect(seen.description.size).toBe(PAGES.length)
  const sitemap = await (await request.get('/sitemap.xml')).text()
  const listed = [...sitemap.matchAll(/<loc>https:\/\/[^/]+([^<]*)<\/loc>/g)].map((match) => match[1])
  expect(listed.sort()).toEqual([...PAGES].sort())
  expect(await (await request.get('/robots.txt')).text()).toContain('/sitemap.xml')
})

test('the list of files that wait for the release is exact', async ({ page }) => {
  const linked = new Set<string>()
  for (const path of PAGES) {
    await page.goto(path)
    const html = await page.locator('body').evaluate((body) => body.innerHTML)
    for (const match of html.matchAll(new RegExp(REPO_FILE, 'g'))) linked.add(match[1]!)
  }
  for (const file of AFTER_RELEASE) expect(linked, file).toContain(file)
  const missing = [...linked].filter((file) => onMain(file) === false)
  test.skip(onMain('README.md') === undefined, 'git does not know origin/main here')
  expect(missing.sort()).toEqual([...AFTER_RELEASE].sort())
})

test('the guide for agents is linked by its name in capitals, with what it is', async ({ page }) => {
  await page.goto('/agents/')
  const guide = page.locator('a[href$="/docs/AGENTS.md"]')
  await expect(guide).toHaveText('AGENTS.md: the whole guide')
  const names = await page.locator('main a').evaluateAll((all) => all.map((a) => a.textContent!.trim()))
  expect(names.filter((name) => /^\S+\.md$/.test(name))).toEqual([])
})

/** A word and its number, or a command and its flag, with a plain space between them: a line could break there. */
const LOOSE_NUMBER = /\b(?:[Cc]onsoles?|[Dd]igits|tmux) \d|\d (?:columns|consoles|terminals|MB|KB)\b| --[a-z]/g

test('a number never leaves its word, a flag never leaves its command', async ({ page }) => {
  for (const path of PAGES) {
    await page.goto(path, { waitUntil: 'networkidle' })
    const loose = await page.locator('main').evaluate((main, pattern) => {
      const texts = document.createTreeWalker(main, NodeFilter.SHOW_TEXT)
      const found: string[] = []
      while (texts.nextNode()) {
        const node = texts.currentNode
        if (node.parentElement!.closest('pre, code, .terminal, .hidden, script, style')) continue
        found.push(...(node.textContent!.match(new RegExp(pattern, 'g')) ?? []))
      }
      return found
    }, LOOSE_NUMBER.source)
    expect(loose, path).toEqual([])
  }
})

test('search engines get the name of the site, a PNG icon, and no address of a missing page', async ({ page, request }) => {
  await page.goto('/')
  const data = JSON.parse((await page.locator('script[type="application/ld+json"]').textContent())!)
  expect(data).toMatchObject({ '@type': 'WebSite', name: 'pTTY' })
  expect(data.url).toBe(await page.locator('link[rel=canonical]').getAttribute('href'))
  const icon = await request.get((await page.locator('link[rel=icon][type="image/png"]').getAttribute('href'))!)
  expect(icon.headers()['content-type']).toBe('image/png')
  const manifest = await (await request.get('/site.webmanifest')).json()
  const icons = ['/favicon.ico', '/ptty.svg', '/apple-touch-icon.png', ...manifest.icons.map(({ src }: { src: string }) => src)]
  for (const path of icons) expect((await request.get(path)).status(), path).toBe(200)
  await page.goto('/404.html')
  await expect(page.locator('meta[name=robots]')).toHaveAttribute('content', 'noindex')
  await expect(page.locator('link[rel=canonical]')).toHaveCount(0)
})
