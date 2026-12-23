/**
 * Makes the 1280x640 picture for links and for GitHub from the built page, so
 * that it always shows the real screen. Run `npm run build` first.
 */
import { copyFile } from 'node:fs/promises'
import { fileURLToPath } from 'node:url'
import { chromium } from '@playwright/test'
import { preview } from 'astro'

const PORT = 4351
const root = fileURLToPath(new URL('..', import.meta.url))
const target = `${root}public/social.png`

const LAYOUT = `
  nav, .repo, .get, .story, .controls { display: none !important; }
  :root:root:root header.wide { min-height: 3rem; padding: 0.5rem 2rem 0; }
  :root:root:root header .name { font-size: 1.75rem; }
  :root:root:root .hero { grid-template: auto 1fr auto / 2rem minmax(0, 1fr) 2rem 36rem 2rem; height: calc(640px - 3rem); }
  :root:root:root .hero h1 { grid-area: 1 / 2 / 2 / 5; white-space: nowrap; padding: 0 0 1rem; font-size: 4.25rem; }
  :root:root:root .hero .pitch { font-size: 2.625rem; line-height: 1.2; }
  :root:root:root .hero .monitor { grid-row: 2; margin: 0; }
  :root:root:root .hero > .deck { --gutter: 2rem; grid-row: 3; }
`

const server = await preview({ root, logLevel: 'error', server: { host: '127.0.0.1', port: PORT } })
const browser = await chromium.launch({ channel: 'chrome' })
const page = await browser.newPage({
  viewport: { width: 1280, height: 640 },
  colorScheme: 'light',
  reducedMotion: 'reduce',
})
await page.goto(`http://127.0.0.1:${PORT}/`, { waitUntil: 'networkidle' })
await page.addStyleTag({ content: LAYOUT })
await page.evaluate(() => document.fonts.ready)
await page.screenshot({ path: target })
await browser.close()
await server.stop()
await copyFile(target, `${root}../docs/images/social.png`)
process.exit(0)
