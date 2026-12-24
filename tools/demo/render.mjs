// Turns recordings into pictures: stills as PNG, the tour as animated WebP.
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
const STILLS = path.join(IN, 'stills')
const USED = { 'full-manager': 'manager.png', 'phone-console': 'phone.png' } // the stills README.md shows
const TICK = 0.1 // seconds between possible frames
const KEY_DOWN = 0.5 // how long a key stays pressed
const SCALE = 1.5 // sharp on GitHub, which shows the picture up to about 900 px wide
const POSTER = 1.5 // seconds of the first frame, also the still for people without animations
const END_CARD = 3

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
      await shoot(page, path.join(STILLS, `${data}.png`))
      if (USED[data]) fs.copyFileSync(path.join(STILLS, `${data}.png`), path.join(OUT, USED[data]))
    }
  }
  await page.close()
}

// Calls to stage.html for one recorded event: [time, function, arguments]
function calls([kind, at, data]) {
  if (kind === 'out') return [[at, 'feed', [data]]]
  if (kind === 'key') return [[at, 'key', [true]], [at + KEY_DOWN, 'key', [false]]]
  return ['step', 'cap', 'lost', 'card'].includes(kind) ? [[at, kind, [data]]] : []
}

async function tourFrames(browser) {
  const page = await open(browser, 'tour', SCALE)
  const call = (fn, ...args) => page.evaluate(([f, a]) => window[f](...a), [fn, args])
  // Sort is stable, so calls with the same time keep their order.
  const queue = events('tour').flatMap(calls).sort((a, b) => a[0] - b[0])

  fs.rmSync(FRAMES, { recursive: true, force: true })
  fs.mkdirSync(FRAMES, { recursive: true })
  const frames = []
  const frame = async (file, now) => {
    await page.evaluate(() => new Promise(requestAnimationFrame))
    await shoot(page, path.join(FRAMES, file))
    frames.push({ file, now })
  }
  for (let now = 0; queue.length; now += TICK) {
    let changed = false
    for (; queue[0]?.[0] <= now; changed = true) {
      const [, fn, args] = queue.shift()
      await call(fn, ...args)
    }
    if (changed) await frame(`${String(frames.length + 1).padStart(4, '0')}.png`, now)
  }
  // The film opens with its own end card, all steps still ahead.
  await call('card', false)
  await frame('0000.png', -POSTER)
  frames.unshift(frames.pop())
  await page.close()

  const seconds = frames.map((f, i) => (frames[i + 1]?.now ?? f.now + END_CARD) - f.now)
  const list = frames.map((f, i) => `file '${f.file}'\nduration ${seconds[i].toFixed(2)}`).join('\n')
  fs.writeFileSync(path.join(FRAMES, 'list.txt'), `${list}\n`)
  return { count: frames.length, length: seconds.reduce((a, b) => a + b) }
}

function encode() {
  const film = path.join(OUT, 'demo.webp')
  execFileSync('ffmpeg', ['-v', 'error', '-y', '-f', 'concat', '-i', 'list.txt', '-fps_mode', 'passthrough',
    '-c:v', 'libwebp_anim', '-lossless', '1', '-loop', '0', film], { cwd: FRAMES, stdio: 'inherit' })
  // ffmpeg makes up how long the last frame lasts. Its duration (ms) is 20 bytes into the last ANMF chunk.
  const bytes = fs.readFileSync(film)
  bytes.writeUIntLE(END_CARD * 1000, bytes.lastIndexOf('ANMF') + 20, 3)
  fs.writeFileSync(film, bytes)
}

const browser = await chromium.launch({ channel: 'chrome', args: ['--allow-file-access-from-files'] })
for (const folder of [OUT, STILLS]) fs.mkdirSync(folder, { recursive: true })
await stills(browser, 'full')
await stills(browser, 'phone')
const { count, length } = await tourFrames(browser)
await browser.close()
encode()
console.log(`demo.webp ${(fs.statSync(path.join(OUT, 'demo.webp')).size / 1e6).toFixed(2)} MB, ${count} frames, ${length.toFixed(1)} s`)
