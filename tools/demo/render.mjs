// Turns recordings into pictures: stills as PNG, the tour as animated GIF and WebP.
// usage: node render.mjs [recordings] [images]
import { chromium } from 'playwright-core'
import { execFileSync } from 'node:child_process'
import fs from 'node:fs'
import path from 'node:path'
import { fileURLToPath, pathToFileURL } from 'node:url'

const HERE = path.dirname(fileURLToPath(import.meta.url))
const IN = path.resolve(process.argv[2] ?? path.join(HERE, 'out'))
const OUT = path.resolve(process.argv[3] ?? path.join(HERE, '../../docs/images'))
const FRAMES = path.join(IN, 'frames')
const TICK = 0.1 // seconds between possible frames
const KEY_DOWN = 0.35 // how long a key stays pressed
const KEY_SHOWN = 1.6
const LAST_FRAME = 1.5

const events = name => fs.readFileSync(path.join(IN, `${name}.jsonl`), 'utf8').trim().split('\n').map(line => JSON.parse(line))

async function open(browser, name, scale) {
  const page = await browser.newPage({ viewport: { width: 2200, height: 1300 }, deviceScaleFactor: scale })
  page.on('pageerror', error => { throw error })
  await page.goto(pathToFileURL(path.join(HERE, 'stage.html')).href)
  const [cols, rows] = events(name)[0][2]
  await page.evaluate(args => window.setup(...args), [cols, rows, name === 'tour'])
  return page
}

const shoot = async (page, file) => (await page.$('#stage')).screenshot({ path: file, omitBackground: true })

async function stills(browser, name) {
  const page = await open(browser, name, 1)
  for (const [kind, , data] of events(name)) {
    if (kind === 'out') await page.evaluate(text => window.feed(text), data)
    if (kind === 'shot') {
      await page.waitForTimeout(80)
      await shoot(page, path.join(OUT, `${data}.png`))
    }
  }
  await page.close()
}

// Overlay changes caused by one key press or click: [time offset, function, arguments]
function overlay(kind, data) {
  if (kind === 'cap') return [[0, 'caption', [data]]]
  if (kind === 'key') return [[0, 'keys', [data, true]], [KEY_DOWN, 'keys', [data, false]], [KEY_SHOWN, 'keys', ['', false]]]
  if (kind === 'click') {
    return [[0, 'pointer', [...data, false]], [0.4, 'pointer', [...data, true]], [0.4, 'keys', ['Click', true]],
      [0.4 + KEY_DOWN, 'pointer', [...data, false]], [0.4 + KEY_DOWN, 'keys', ['Click', false]],
      [KEY_SHOWN, 'pointer', [0, 0, false]], [KEY_SHOWN, 'keys', ['', false]]]
  }
  return []
}

async function tourFrames(browser) {
  const page = await open(browser, 'tour', 1)
  const recorded = events('tour')
  // Sort is stable, so calls with the same time keep their order.
  const calls = recorded.flatMap(([kind, at, data]) => kind === 'out'
    ? [[at, 'feed', [data]]]
    : overlay(kind, data).map(([offset, fn, args]) => [at + offset, fn, args]))
    .sort((a, b) => a[0] - b[0])
  // A later key replaces an earlier one that is still on screen.
  const presses = recorded.filter(e => e[0] === 'key' || e[0] === 'click').map(e => e[1])
  const stale = ([at, fn, args]) => fn === 'keys' && args[0] === '' && presses.some(p => p > at - KEY_SHOWN && p <= at)

  fs.rmSync(FRAMES, { recursive: true, force: true })
  fs.mkdirSync(FRAMES, { recursive: true })
  const frames = []
  const end = recorded.at(-1)[1]
  for (let now = 0, next = 0; now <= end; now += TICK) {
    let changed = false
    for (; next < calls.length && calls[next][0] <= now; next++) {
      if (stale(calls[next])) continue
      const [, fn, args] = calls[next]
      await page.evaluate(([f, a]) => window[f](...a), [fn, args])
      changed = true
    }
    if (!changed) continue
    await page.evaluate(() => new Promise(requestAnimationFrame))
    const file = `${String(frames.length).padStart(4, '0')}.png`
    await shoot(page, path.join(FRAMES, file))
    frames.push({ file, now })
  }
  const seconds = frames.map((f, i) => (frames[i + 1]?.now ?? f.now + LAST_FRAME) - f.now)
  const list = frames.map((f, i) => `file '${f.file}'\nduration ${seconds[i].toFixed(2)}`).join('\n')
  fs.writeFileSync(path.join(FRAMES, 'list.txt'), `${list}\nfile '${frames.at(-1).file}'\n`)
  await page.close()
  return frames.length
}

function encode() {
  const ffmpeg = (...args) => execFileSync('ffmpeg', ['-v', 'error', '-y', '-f', 'concat', '-i', 'list.txt', ...args], { cwd: FRAMES, stdio: 'inherit' })
  const palette = 'split[a][b];[a]palettegen=max_colors=96:stats_mode=full[p];[b][p]paletteuse=dither=none:diff_mode=rectangle'
  ffmpeg('-fps_mode', 'passthrough', '-vf', palette, '-loop', '0', path.join(OUT, 'demo.gif'))
  ffmpeg('-fps_mode', 'passthrough', '-c:v', 'libwebp_anim', '-lossless', '1', '-loop', '0', path.join(OUT, 'demo.webp'))
}

const browser = await chromium.launch({ channel: 'chrome', args: ['--allow-file-access-from-files'] })
fs.mkdirSync(OUT, { recursive: true })
await stills(browser, 'full')
await stills(browser, 'phone')
const count = await tourFrames(browser)
await browser.close()
encode()
for (const file of ['demo.gif', 'demo.webp']) {
  console.log(file, `${(fs.statSync(path.join(OUT, file)).size / 1e6).toFixed(2)} MB`, `${count} frames`)
}
