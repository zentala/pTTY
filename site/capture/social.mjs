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
 * The first page without its menu, text and steps: name, headline and the whole
 * stage, drawn at its full width and then made smaller, so that the terminal
 * keeps its bar and ends level with the server box.
 */
// 76rem of stage in the 1216 px between the margins of the picture.
const STAGE_ZOOM = 0.94
const LAYOUT = `
  nav, .tools, .get, .controls, .lead, .facts, .fine, .steps, .demo .note, main > :not(.hero), footer { display: none !important; }
  :root:root:root header.wide { padding-block: 2rem 0; }
  :root:root:root header .name { font-size: 1.75rem; }
  :root:root:root .hero { gap: 0.5rem; padding-block: 0.25rem 0; }
  :root:root:root .hero .demo { margin-top: 0.75rem; }
  :root:root:root .stage { zoom: ${STAGE_ZOOM}; width: 76rem; max-width: none; margin-inline: auto; }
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
