/** Lighthouse on every built page, phone and desktop. Fails below 95 in any category. */
import { fileURLToPath } from 'node:url'
import { preview } from 'astro'
import { launch } from 'chrome-launcher'
import lighthouse, { desktopConfig } from 'lighthouse'

const PORT = 4353
const MINIMUM = 95
const PAGES = ['/', '/install/', '/use/', '/agents/', '/compare/']
const root = fileURLToPath(new URL('..', import.meta.url))

const server = await preview({ root, logLevel: 'error', server: { host: '127.0.0.1', port: PORT } })
const chrome = await launch({ chromeFlags: ['--headless=new'] })
let failed = false
for (const path of PAGES) {
  for (const [name, config] of [['phone', undefined], ['desktop', desktopConfig]]) {
    const { lhr } = await lighthouse(`http://127.0.0.1:${PORT}${path}`, { port: chrome.port, logLevel: 'error' }, config)
    const scores = Object.values(lhr.categories).map(({ title, score }) => [title, Math.round(score * 100)])
    console.log(`${path} ${name}: ${scores.map(([title, score]) => `${title} ${score}`).join(', ')}`)
    for (const audit of Object.values(lhr.audits)) {
      if (audit.score !== null && audit.score < 0.9 && audit.scoreDisplayMode !== 'informative') console.log(`  ${audit.id}: ${audit.displayValue ?? audit.title}`)
    }
    failed ||= scores.some(([, score]) => score < MINIMUM)
  }
}
try {
  chrome.kill()
} catch (error) {
  console.log(`Chrome left its temporary profile behind: ${error.code}`)
}
await server.stop()
process.exit(failed ? 1 : 0)
