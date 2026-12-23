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

/** The first screen of the first page without its menu and buttons: name, headline, the five steps, the whole terminal with its bar. */
const LAYOUT = `
  nav, .tools, .get, .controls, .pitch .name, .demo .note, main > :not(.hero), footer { display: none !important; }
  :root:root:root header.wide { padding-block: 0.75rem 0; }
  :root:root:root header .name { font-size: 1.75rem; }
  :root:root:root .hero { gap: 0.5rem; padding-block: 0.25rem 0; }
  :root:root:root .hero .demo { margin-top: 0.5rem; }
  body { zoom: 0.95; }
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
