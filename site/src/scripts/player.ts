/** Connects the keys, the tabs, the buttons and the tour to the recorded consoles. */
import { OPENING_SECOND, type Recording } from '../lib/screens'
import { Clock } from './clock'
import { Consoles } from './consoles'
import { consoleOf, inView, isTyping } from './keyboard'
import { Tour, type TourStep } from './tour'

const REPAINT_MS = 250
const KEY_DOWN_MS = 260
const WIDE = window.matchMedia('(min-width: 43.75rem)')
const CALM = window.matchMedia('(prefers-reduced-motion: reduce)')

const root = document.querySelector<HTMLElement>('[data-player]')!
const find = <T extends HTMLElement>(selector: string) => root.querySelector<T>(selector)!
/** Keys work while one of these can be seen; in a narrow window they do not fit together. */
const PARTS = [find('.monitor'), find('.keys')]
const caption = find('[data-caption]')
const say = find('[data-say]')
const pauseButton = find('[data-pause]')
const cutButton = find('[data-cut]')
const digits = find<HTMLInputElement>('[data-digits]')

const recordings = new Map<number, Recording>()
const columns = () => (WIDE.matches ? 80 : 48)
const clock = new Clock(OPENING_SECOND)
const consoles = new Consoles(root, clock, () => recordings.get(columns()))
const tour = new Tour(act)
let cutAt = 0

async function load() {
  const cols = columns()
  if (!recordings.has(cols)) recordings.set(cols, await (await fetch(`/screens-${cols}.json`)).json())
  consoles.paint()
}

function sink(n: number) {
  const caps = root.querySelectorAll(`[data-key='${n}'], [data-ctrl]`)
  caps.forEach((cap) => cap.classList.add('down'))
  window.setTimeout(() => caps.forEach((cap) => cap.classList.remove('down')), KEY_DOWN_MS)
}

function setLine(connected: boolean) {
  if (connected) consoles.connect()
  else {
    cutAt = clock.now()
    consoles.cut()
  }
  cutButton.textContent = connected ? 'Cut the connection' : 'Connect again'
}

function act(step: TourStep) {
  caption.textContent = step.caption
  if ('key' in step) {
    sink(step.key)
    consoles.open(step.key)
  }
  if ('cut' in step) setLine(false)
  if ('connect' in step) setLine(true)
}

/** A key pressed by the visitor. */
function press(n: number) {
  tour.stop()
  sink(n)
  if (consoles.offline) {
    const what = n === 11 ? 'the list' : n === 12 ? 'the help' : `console ${n}`
    caption.textContent = say.textContent = `No connection, so ${what} does not open. The consoles still run on the server.`
    return
  }
  consoles.open(n)
  caption.textContent = say.textContent = consoles.describe(n)
}

function setPlaying(playing: boolean) {
  if (playing) {
    clock.play()
    tour.play()
  } else {
    clock.pause()
    tour.pause()
  }
  pauseButton.textContent = playing ? 'Pause' : 'Play'
}

document.addEventListener('keydown', (event) => {
  if (event.repeat || isTyping(event) || !PARTS.some(inView)) return
  if (event.key === 'Escape') {
    const below = consoles.closePopup()
    if (below === null) return
    tour.stop()
    caption.textContent = say.textContent = consoles.describe(below)
    return
  }
  const n = consoleOf(event, digits.checked)
  if (n === null) return
  event.preventDefault()
  press(n)
})
root.addEventListener('click', (event) => {
  const hit = (event.target as Element).closest<HTMLElement>('[data-key], [data-tab]')
  if (hit) press(Number(hit.dataset.key ?? hit.dataset.tab))
})
pauseButton.addEventListener('click', () => setPlaying(!clock.running))
cutButton.addEventListener('click', () => {
  tour.stop()
  const connected = consoles.offline
  setLine(connected)
  caption.textContent = say.textContent = connected
    ? clock.now() > cutAt
      ? 'Connected. The agent never stopped.'
      : 'Connected. Playback is paused, so nothing moved.'
    : 'The connection is gone. The consoles still run on the server.'
})
WIDE.addEventListener('change', load)

setPlaying(!CALM.matches)
load().then(() => window.setInterval(() => consoles.paintScreen(), REPAINT_MS))
