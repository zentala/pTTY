/** Connects the keys, the tabs and the buttons of "Use" to the recorded consoles. */
import { DIAL_MS, LINE, TYPE_MS, type Line } from '../lib/line'
import { NARROW_COLS, OPENING_SECOND, WIDE_COLS, WIDE_QUERY, type Recording } from '../lib/screens'
import { tie } from '../lib/words'
import { Clock } from './clock'
import { Consoles } from './consoles'
import { consoleOf, inView, isAnswer, isTyping } from './keyboard'
import { paintKeys } from './keys'
import { chordUsed } from './leave-guard'
import { lifeOf, paintLife } from './life'

const REPAINT_MS = 250
const KEY_DOWN_MS = 260
/** Before the first key of the command typed again, and between its last key and Enter. */
const PROMPT_MS = 500
const ENTER_MS = 350
/** How long the row under the window says "Connected" before it speaks of the screen again. */
const CONNECTED_MS = 2500
/** The film of the upgrade is the longest one: where it ends, the recording ends. */
const LONGEST = '1'
const WIDE = window.matchMedia(WIDE_QUERY)
/** What the hint proposes, one after another: the agent that waits, a running program, a sleeping console, and back. */
const TOUR = [2, 4, 9, 1]
const CALM = window.matchMedia('(prefers-reduced-motion: reduce)')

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
const hints = root.querySelectorAll('.hint .top, [data-hint]')
/** The consoles the visitor has opened. */
const seen = new Set<number>()

const recordings = new Map<number, Recording>()
const columns = () => (WIDE.matches ? WIDE_COLS : NARROW_COLS)
const clock = new Clock(OPENING_SECOND)
const consoles = new Consoles(root, clock, () => recordings.get(columns()))
/** The SSH line of the visitor's own computer. */
let line: Line = 'on'
let cutAt = 0
let connectedAt = -Infinity
/** The steps of "Connect again" that are still to come. */
let redial: number[] = []

/** How many seconds the recording has. */
const length = () => recordings.get(columns())?.screens[LONGEST]?.at(-1)?.[0] ?? 0

/** The buttons and the row under the window, from the state of the line, the clock and the screen. */
function paint() {
  const end = length()
  const over = end > 0 && clock.now() >= end
  if (over && clock.running) clock.pause()
  root.dataset.line = line
  pauseButton.dataset.state = over ? 'replay' : clock.running ? 'pause' : 'play'
  cutButton.dataset.state = line === 'on' ? 'cut' : 'connect'
  cutButton.setAttribute('aria-disabled', String(redial.length > 0))
  paintLife(find('[data-life]'), consoles, clock, lifeOf(consoles, clock, line, Date.now() - connectedAt < CONNECTED_MS, over), end)
}
consoles.painted = () => {
  paintKeys(root, consoles)
  paint()
}

async function load() {
  const cols = columns()
  if (!recordings.has(cols)) recordings.set(cols, await (await fetch(`/screens-${cols}.json`)).json())
  consoles.paint()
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

function cut() {
  cutAt = clock.now()
  line = 'lost'
  consoles.cut()
  tell('The connection is gone. The consoles still run on the server.')
}

function connected() {
  redial = []
  line = 'on'
  connectedAt = Date.now()
  consoles.connect()
  tell(clock.now() > cutAt ? `${LINE.on}. The upgrade never stopped.` : `${LINE.on}. Playback is paused, so nothing moved.`)
}

/** "Connect again" as on the first page: the prompt, the command typed again, Enter, the wait, the connection. */
function connectAgain() {
  if (CALM.matches) return connected()
  const at = (ms: number, act: () => void) => redial.push(window.setTimeout(act, ms))
  consoles.cut('retype')
  tell('You type the same command again.')
  const keys = consoles.frames - 2
  for (let n = 1; n <= keys; n++) at(PROMPT_MS + n * TYPE_MS, () => consoles.cut('retype', n))
  const enter = PROMPT_MS + keys * TYPE_MS + ENTER_MS
  at(enter, () => {
    line = 'dial'
    consoles.cut('retype', keys + 1)
    tell(`${LINE.dial}.`)
  })
  at(enter + DIAL_MS, connected)
  paint()
}

/** A key pressed by the visitor. */
function press(n: number) {
  sink(n)
  if (consoles.offline) {
    const what = n === 11 ? 'the list' : n === 12 ? 'the help' : tie(`console ${n}`)
    return tell(`${LINE.lost}, so ${what} does not open. The consoles still run on the server.`)
  }
  consoles.open(n)
  tell(consoles.describe(n))
  seen.add(n)
  const next = TOUR.find((stop) => !seen.has(stop)) ?? (consoles.current === TOUR[0] ? 1 : TOUR[0])
  hints.forEach((hint) => (hint.textContent = String(next)))
}

/** The visitor answers the agent: Enter, y, or a click. Nobody else does. */
function answer() {
  if (!consoles.asking) return false
  consoles.answer(consoles.current)
  tell(consoles.describe(consoles.current))
  paint()
  return true
}

/** Play, Pause, or the page as it opened when the recording is over. */
function setPlaying(playing: boolean) {
  if (playing && length() && clock.now() >= length()) {
    redial.forEach((step) => window.clearTimeout(step))
    redial = []
    line = 'on'
    clock.seek(OPENING_SECOND)
    consoles.reset()
    tell(OPENING)
  }
  if (playing) clock.play()
  else clock.pause()
  consoles.paint()
}

document.addEventListener('keydown', (event) => {
  if (event.repeat || isTyping(event) || !PARTS.some(inView)) return
  if (event.key === 'Escape') {
    const below = consoles.closePopup()
    if (below !== null) tell(consoles.describe(below))
    return
  }
  if (isAnswer(event, consoles.current) && answer()) return event.preventDefault()
  const n = consoleOf(event)
  if (n === null) return
  event.preventDefault()
  if (event.ctrlKey) chordUsed()
  press(n)
})
root.addEventListener('click', (event) => {
  const hit = (event.target as Element).closest<HTMLElement>('[data-key], [data-tab], [data-go], [data-yes], [data-answer]')
  if (!hit) return
  if ('yes' in hit.dataset || 'answer' in hit.dataset) return void answer()
  press(Number(hit.dataset.key ?? hit.dataset.tab ?? hit.dataset.go))
})
pauseButton.addEventListener('click', () => setPlaying(!clock.running))
cutButton.addEventListener('click', () => {
  // The command is on its way: one more click changes nothing.
  if (redial.length) return
  if (line === 'on') cut()
  else connectAgain()
})
WIDE.addEventListener('change', load)

load().then(() => {
  setPlaying(!CALM.matches)
  window.setInterval(() => {
    consoles.paintScreen()
    paint()
  }, REPAINT_MS)
})
