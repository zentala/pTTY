/**
 * Makes the icons of the site from one drawing: the logo with a blue screen,
 * its lines heavy enough for a browser tab. Run it after a change here:
 * `npm run icons`. Browsers keep an icon for weeks, so a new picture
 * needs new file names (also in src/layouts/Page.astro).
 */
import { mkdir, writeFile } from 'node:fs/promises'
import { fileURLToPath } from 'node:url'
import { chromium } from '@playwright/test'

const SCREEN = '#00afff'
const INK = '#0c0c0c'
const target = (name) => fileURLToPath(new URL(`../public/${name}`, import.meta.url))

const MARK = `<path fill="${SCREEN}" d="M5 1h14a3 3 0 0 1 3 3v11a3 3 0 0 1-3 3h-5.500v2H22v3H2v-3h8.500v-2H5a3 3 0 0 1-3-3V4a3 3 0 0 1 3-3z"/><path d="m6 5.500 4 4-4 4M12.500 13.500H18" fill="none" stroke="${INK}" stroke-width="2.600"/>`
const TAB = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">${MARK}</svg>`
/** A phone cuts the corners itself, so the plate is a full square and the mark keeps clear of the edge. */
const PLATE = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><path fill="${INK}" d="M0 0h24v24H0z"/><g transform="translate(5.040 5.040) scale(0.580)">${MARK}</g></svg>`

const browser = await chromium.launch({ channel: 'chrome' })
const page = await browser.newPage()

async function png(svg, size) {
  await page.setViewportSize({ width: size, height: size })
  await page.setContent(`<style>body{margin:0}svg{display:block;width:100vw;height:100vh}</style>${svg}`)
  return page.screenshot({ omitBackground: true })
}

/** An .ico file with one PNG in it: a header of 6 bytes, one entry of 16, then the picture. */
function ico(picture, size) {
  const head = Buffer.alloc(22)
  head.writeUInt16LE(1, 2)
  head.writeUInt16LE(1, 4)
  head.writeUInt8(size, 6)
  head.writeUInt8(size, 7)
  head.writeUInt16LE(1, 10)
  head.writeUInt16LE(32, 12)
  head.writeUInt32LE(picture.length, 14)
  head.writeUInt32LE(head.length, 18)
  return Buffer.concat([head, picture])
}

await mkdir(target('.'), { recursive: true })
await writeFile(target('ptty.svg'), `${TAB}\n`)
await writeFile(target('favicon.ico'), ico(await png(TAB, 48), 48))
await writeFile(target('ptty-96.png'), await png(TAB, 96))
await writeFile(target('apple-touch-icon.png'), await png(PLATE, 180))
await writeFile(target('ptty-192.png'), await png(PLATE, 192))
await writeFile(target('ptty-512.png'), await png(PLATE, 512))
await browser.close()
