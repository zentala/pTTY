/** Connects the keys, the tabs and the buttons to the recorded consoles. */
import { NARROW_COLS, OPENING_SECOND, WIDE_COLS, WIDE_QUERY, type Recording } from '../lib/screens'
import { tie } from '../lib/words'
import { Clock } from './clock'
import { Consoles } from './consoles'
import { consoleOf, inView, isTyping } from './keyboard'

const REPAINT_MS = 250
const KEY_DOWN_MS = 260
/** The film of the upgrade is the longest one: where it ends, the recording ends. */
const LONGEST = '1'
const WIDE = window.matchMedia(WIDE_QUERY)
const CALM = window.matchMedia('(prefers-reduced-motion: reduce)')
const LIFE = {
  playing: 'Playing',
  paused: 'Paused',
  away: 'No connection',
  'away-paused': 'No connection, paused',
  over: 'The recording is over',
}

const root = document.querySelector<HTMLElement>('[data-player]')!
const find = <T extends HTMLElement>(selector: string) => root.querySelector<T>(selector)!
/** Keys work while one of these can be seen; in a narrow window they do not fit together. */
const PARTS = [find('.monitor'), find('.keys')]
const caption = find('[data-caption]')
const say = find('[data-say]')
/** What the page says when it opens. */
const OPENING = caption.textContent!
const pauseButton = find('[data-pause]')
const cutButton = find('[data-cut]')
const life = find('[data-life]')
const digits = find<HTMLInputElement>('[data-digits]')

const recordings = new Map<number, Recording>()
const columns = () => (WIDE.matches ? WIDE_COLS : NARROW_COLS)
const clock = new Clock(OPENING_SECOND)
const consoles = new Consoles(root, clock, () => recordings.get(columns()))
let cutAt = 0

/** How many seconds the recording has. */
const length = () => recordings.get(columns())?.screens[LONGEST]?.at(-1)?.[0] ?? 0
const minutes = (seconds: number) => `${Math.floor(seconds / 60)}:${String(Math.floor(seconds % 60)).padStart(2, '0')}`

/** The row under the window: the state in a word, the server's clock, and how far the recording is. */
function paintLife() {
  const end = length()
  const now = Math.min(clock.now(), end)
  const over = end > 0 && now >= end
  if (over && clock.running) clock.pause()
  const state = over ? 'over' : consoles.offline ? (clock.running ? 'away' : 'away-paused') : clock.running ? 'playing' : 'paused'
  life.dataset.state = state
  pauseButton.dataset.state = over ? 'replay' : clock.running ? 'pause' : 'play'
  find('[data-life-state]').textContent = LIFE[state]
  find('[data-life-clock]').textContent = minutes(now)
  find('[data-life-length]').textContent = minutes(end)
  find('[data-life-bar]').style.width = end ? `${(now / end) * 100}%` : '0'
}

async function load() {
  const cols = columns()
  if (!recordings.has(cols)) recordings.set(cols, await (await fetch(`/screens-${cols}.json`)).json())
  consoles.paint()
  paintLife()
}

/** Ctrl and the key go down together, as the fingers do. */
function sink(n: number) {
  const caps = root.querySelectorAll(`[data-key='${n}'], [data-ctrl]`)
  caps.forEach((cap) => cap.classList.add('down'))
  window.setTimeout(() => caps.forEach((cap) => cap.classList.remove('down')), KEY_DOWN_MS)
}

function tell(text: string) {
  caption.textContent = say.textContent = text
}

function setLine(connected: boolean) {
  if (connected) consoles.connect()
  else {
    cutAt = clock.now()
    consoles.cut()
  }
  cutButton.dataset.state = connected ? 'cut' : 'connect'
  paintLife()
}

/** A key pressed by the visitor. */
function press(n: number) {
  sink(n)
  if (consoles.offline) {
    const what = n === 11 ? 'the list' : n === 12 ? 'the help' : tie(`console ${n}`)
    return tell(`No connection, so ${what} does not open. The consoles still run on the server.`)
  }
  consoles.open(n)
  tell(consoles.describe(n))
}

/** Play, Pause, or the page as it opened when the recording is over. */
function setPlaying(playing: boolean) {
  if (playing && length() && clock.now() >= length()) {
    clock.seek(OPENING_SECOND)
    consoles.reset()
    consoles.paint()
    cutButton.dataset.state = 'cut'
    tell(OPENING)
  }
  if (playing) clock.play()
  else clock.pause()
  consoles.paintScreen()
  paintLife()
}

document.addEventListener('keydown', (event) => {
  if (event.repeat || isTyping(event) || !PARTS.some(inView)) return
  if (event.key === 'Escape') {
    const below = consoles.closePopup()
    if (below !== null) tell(consoles.describe(below))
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
  const connected = consoles.offline
  setLine(connected)
  if (!connected) return tell('The connection is gone. The consoles still run on the server.')
  tell(clock.now() > cutAt ? 'Connected. The upgrade never stopped.' : 'Connected. Playback is paused, so nothing moved.')
})
WIDE.addEventListener('change', load)

load().then(() => {
  setPlaying(!CALM.matches)
  window.setInterval(() => {
    consoles.paintScreen()
    paintLife()
  }, REPAINT_MS)
})
