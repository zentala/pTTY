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

/**
 * The moment the page is about: the connection is lost and the server still works.
 * NOTE(intent): people see this picture a few hundred pixels wide, in a feed. So the
 * page is laid out in a small window, with the narrow recording, and drawn larger:
 * name, headline, and the stage running out of the picture at the bottom.
 */
const WIDTH = 920
const PICTURE = { width: 1280, height: 640 }
const LAYOUT = `
  nav, .tools, .get, .controls, .lead, .facts, .steps, .demo .note, .laptop .close, main > :not(.hero), footer { display: none !important; }
  :root { overflow: hidden; }
  :root:root:root header.wide { padding-block: 1.25rem 0; }
  :root:root:root .hero { gap: 0; padding-block: 0.125rem 0; }
  :root:root:root h1 { font-size: 2.53rem; white-space: nowrap; }
  :root:root:root .hero .demo { margin-top: 1rem; }
  :root:root:root .stage { grid-template-columns: minmax(0, 30rem) 1fr 17rem; }
`

const server = await preview({ root, logLevel: 'error', server: { host: '127.0.0.1', port: PORT } })
const browser = await chromium.launch({ channel: 'chrome' })
const page = await browser.newPage({
  viewport: { width: WIDTH, height: (WIDTH * PICTURE.height) / PICTURE.width },
  deviceScaleFactor: PICTURE.width / WIDTH,
  colorScheme: 'light',
  reducedMotion: 'reduce',
})
await page.goto(`http://127.0.0.1:${PORT}/`, { waitUntil: 'networkidle' })
await page.locator("[data-step='1']").click()
await page.addStyleTag({ content: LAYOUT })
await page.evaluate(() => document.fonts.ready)
await page.screenshot({ path: target })
await browser.close()
await server.stop()
await copyFile(target, `${root}../docs/images/social.png`)
process.exit(0)
