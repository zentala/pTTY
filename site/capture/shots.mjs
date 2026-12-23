/**
 * Screenshots and a count of visible words, for looking at the page by eye.
 * usage: node capture/shots.mjs <base url> <out dir> <widths> <themes> <paths...>
 * example: node capture/shots.mjs http://127.0.0.1:4354 shots 1280,390 light,dark / /use
 */
import { chromium } from '@playwright/test'

const [base, out, widths, themes, ...paths] = process.argv.slice(2)
const TALL = { phone: 844, desktop: 800 }
const PHONE_BELOW = 700

/** Words a visitor reads: no terminal content, no text for screen readers only. */
function countWords() {
  const clone = document.body.cloneNode(true)
  clone.querySelectorAll('.terminal, script, style, .hidden, svg title, [hidden]').forEach((e) => e.remove())
  const host = document.createElement('div')
  host.append(clone)
  document.documentElement.append(host)
  const words = clone.innerText.split(/\s+/).filter((word) => /[\p{L}\p{N}]/u.test(word)).length
  host.remove()
  return { words, height: document.documentElement.scrollHeight }
}

const browser = await chromium.launch({ channel: 'chrome' })
for (const path of paths) {
  for (const width of widths.split(',').map(Number)) {
    for (const colorScheme of themes.split(',')) {
      const height = width < PHONE_BELOW ? TALL.phone : TALL.desktop
      const page = await browser.newPage({ viewport: { width, height }, colorScheme, reducedMotion: 'reduce' })
      const errors = []
      page.on('console', (message) => message.type() === 'error' && errors.push(message.text()))
      page.on('pageerror', (error) => errors.push(error.message))
      await page.goto(base + path, { waitUntil: 'networkidle' })
      await page.evaluate(() => document.fonts.ready)
      const name = `${out}/${path.replace(/\//g, '') || 'home'}-${width}-${colorScheme}`
      await page.screenshot({ path: `${name}-full.png`, fullPage: true })
      await page.screenshot({ path: `${name}-fold.png` })
      const stats = await page.evaluate(countWords)
      console.log(path, width, colorScheme, JSON.stringify(stats), errors.length ? `ERRORS ${errors.join(' | ')}` : 'console clean')
      await page.close()
    }
  }
}
await browser.close()
