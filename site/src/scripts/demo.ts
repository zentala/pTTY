/**
 * The guided demo of the first page. Every step is a small film (src/lib/demo.ts,
 * played by stage.ts); the visitor can stop it at any moment by choosing a step,
 * clicking a tab, closing the window or pressing a key. Only Pause stops its clock.
 */
import { OPENING_SECOND, STAGE_CONSOLES, STAGE_WIDE_QUERY, STEPS } from '../lib/demo'
import { LINE } from '../lib/line'
import { NARROW_COLS, WIDE_COLS, type Recording } from '../lib/screens'
import { Clock } from './clock'
import { Consoles } from './consoles'
import { freeSentence, type Offer } from './free-sentence'
import { CLICK } from './hands'
import { Stage } from './stage'
import { Timeline } from './timeline'
import { whenSeen } from './when-seen'

const TICK_MS = 400
/** What a click moves the server's clock by, for a visitor who asked for no motion. */
const CALM_SKIP_S = 12
/** How much of the terminal must be in view before the film starts: its upper half, where the command is typed. */
const SEEN = 0.5
const MOUSE = 'mouse'
const UPGRADE = '1'
const CALM = window.matchMedia('(prefers-reduced-motion: reduce)')
const WIDE = window.matchMedia(STAGE_WIDE_QUERY)
const LAST = STEPS.length - 1

const root = document.querySelector<HTMLElement>('[data-demo]')!
const find = <T extends HTMLElement>(selector: string) => root.querySelector<T>(selector)!
const stepButtons = [...root.querySelectorAll<HTMLButtonElement>('[data-step]')]
const [playButton, prevButton, nextButton] = ['[data-play]', '[data-prev]', '[data-next]'].map((s) => find(s)) as Record<0 | 1 | 2, HTMLButtonElement> & HTMLButtonElement[]
const say = find('[data-say]')

const recordings = new Map<number, Recording>()
const columns = () => (WIDE.matches ? WIDE_COLS : NARROW_COLS)
const recording = () => recordings.get(columns())
const clock = new Clock(OPENING_SECOND)
const consoles = new Consoles(root, clock, recording, STAGE_CONSOLES)
const stage = new Stage(root, clock, consoles, recording)
consoles.painted = () => stage.paint()
let index = 0
let playing = false
/** No step has been shown yet: the page still rests where it opened. */
let untouched = true
/** The film starts by itself as soon as its terminal is in view, unless the visitor does something first. */
let waiting = !CALM.matches
/** The automatic run stands still in the middle of a step, until the visitor goes on or does something else. */
let paused = false
/** The end of the step that plays in the automatic run. */
const turn = new Timeline()

/** The stepper and the sentence of step `i`. */
function mark(i: number) {
  index = i
  delete root.dataset.exploring
  root.style.setProperty('--step-ms', `${STEPS[i]!.ms}ms`)
  stepButtons.forEach((button, n) => {
    button.toggleAttribute('data-done', n < i)
    if (n === i) button.setAttribute('aria-current', 'step')
    else button.removeAttribute('aria-current')
  })
  prevButton.disabled = i === 0
  nextButton.disabled = i === LAST
  say.textContent = `${STEPS[i]!.name}. ${STEPS[i]!.parts[0]!.say}`
}

/** The story needs an upgrade that still runs: too near its end, it starts again with the step. */
function keepWorking(i: number) {
  const end = recording()?.screens[UPGRADE]!.at(-1)![0] ?? Infinity
  const rest = STEPS.slice(i).reduce((ms, step) => ms + step.ms, 0) / 1000
  if (clock.now() + rest > end) clock.seek(OPENING_SECOND)
}

/** Step `i` as a film, or as its result for a visitor who asked for no motion. */
function show(i: number) {
  untouched = false
  keepWorking(i)
  mark(i)
  if (CALM.matches) stage.after(i)
  else stage.play(i)
}

/** The automatic run: one step after another, once. */
function run(i: number) {
  show(i)
  turn.at(STEPS[i]!.ms, () => (i < LAST ? run(i + 1) : setPlaying(false)))
}

function setPlaying(now: boolean) {
  playing = now
  waiting = false
  root.toggleAttribute('data-playing', now)
  playButton.dataset.state = now ? 'pause' : index === LAST && !untouched ? 'replay' : 'play'
  if (now) return
  turn.clear()
  if (paused) setPaused(false)
}

/** Pause holds the film, the server's clock and the line of the stepper where they are; Play goes on from there. */
function setPaused(now: boolean) {
  paused = now
  root.toggleAttribute('data-paused', now)
  playButton.dataset.state = now ? 'play' : playing ? 'pause' : playButton.dataset.state
  for (const film of [stage.film, turn]) now ? film.pause() : film.resume()
  if (CALM.matches) return
  if (now) clock.pause()
  else clock.play()
  consoles.paint()
}

/** The visitor chose a step: the run stops, the film of that step plays. */
function go(i: number) {
  if (i < 0 || i > LAST) return
  setPlaying(false)
  if (CALM.matches) clock.skip(CALM_SKIP_S)
  show(i)
  playButton.dataset.state = 'play'
}

/** The visitor does something of their own: the run stops, a sentence says what they see, and the keys they can press stand under it. */
function tell(text: string, offer?: Offer) {
  root.dataset.exploring = ''
  // No step is on show any more; Play goes on with the one after it.
  stepButtons[index]!.removeAttribute('aria-current')
  say.textContent = text
  freeSentence(root, text, offer)
  playButton.dataset.state = 'play'
}

/** What console `n` shows, and Enter under it while its agent waits for an answer. */
const tellConsole = (n: number) => tell(consoles.describe(n), consoles.asking ? 'answer' : undefined)

/** The visitor clicked a tab of the terminal: that console opens, as in pTTY. */
function explore(n: number) {
  setPlaying(false)
  stage.halt()
  if (consoles.offline) return
  if (CALM.matches) clock.skip(CALM_SKIP_S)
  consoles.open(n)
  tellConsole(n)
}

/** The visitor answers the agent: Enter, y, or a click on its first answer. Nobody else does. */
function answer() {
  if (!consoles.asking) return false
  setPlaying(false)
  stage.halt()
  consoles.answer(consoles.current)
  tellConsole(consoles.current)
  return true
}

function closeWindow() {
  setPlaying(false)
  stage.close()
  tell(`Window closed. The server works on. ${CLICK} Terminal to come back.`)
  find('[data-open]').focus({ preventScroll: true })
}

function openWindow() {
  stage.reopen()
  tell('A new terminal. Arrow up brings the command back, Enter runs it.', 'connect')
  root.focus({ preventScroll: true })
}

/** Arrow up, Enter or a click on a laptop that has no connection; Enter also answers the agent. */
function ownKey(key: 'up' | 'enter' | 'any') {
  if (key === 'enter' && answer()) return true
  if (!consoles.offline || root.classList.contains('closed')) return false
  // ssh is on its way: one more key changes nothing, as in a real terminal.
  if (stage.dialing) return true
  setPlaying(false)
  if (consoles.away === 'typing') return go(0), true
  stage.halt()
  const connected = () => (consoles.asking ? tellConsole(consoles.current) : tell(`${LINE.on}. ${consoles.describe(consoles.current)}`))
  const said = stage.nudge(key, connected)
  if (said) tell(said, 'connect')
  return said !== null
}

async function load() {
  const cols = columns()
  if (!recordings.has(cols)) recordings.set(cols, await (await fetch(`/stage-${cols}.json`)).json())
  consoles.paint()
}

playButton.addEventListener('click', () => {
  if (playing) return setPaused(!paused)
  setPlaying(true)
  run(untouched || index === LAST ? 0 : index + 1)
})
prevButton.addEventListener('click', () => go(index - 1))
nextButton.addEventListener('click', () => go(index + 1))
/** A mouse opens a tab when its button goes down, as in tmux; its click is the same act. Touch and keys open it by the click. */
root.addEventListener('pointerdown', (event) => {
  const tab = (event.target as Element).closest<HTMLElement>('[data-tab]')
  if (tab && event.pointerType === MOUSE && event.button === 0) explore(Number(tab.dataset.tab))
})
root.addEventListener('click', (event) => {
  const hit = (event.target as Element).closest<HTMLElement>('[data-step], [data-tab], [data-close], [data-open], [data-own], [data-yes], .screen')
  if (!hit) return
  if ('yes' in hit.dataset) answer()
  else if (hit.dataset.step) go(Number(hit.dataset.step))
  else if (hit.dataset.tab) (event as PointerEvent).pointerType !== MOUSE && explore(Number(hit.dataset.tab))
  else if ('close' in hit.dataset) closeWindow()
  else if ('open' in hit.dataset) openWindow()
  else ownKey((hit.dataset.own as 'up' | 'enter' | undefined) ?? 'any')
})
root.addEventListener('keydown', (event) => {
  if (event.altKey || event.ctrlKey || event.metaKey || event.shiftKey) return
  const target = event.target as Element
  const onControl = target.closest('button:not([data-tab]), a') !== null
  // Enter on the tab of the open console is a key in that console; on another tab it opens that tab.
  const tab = target.closest<HTMLElement>('[data-tab]')
  const inConsole = tab ? consoles.asking && Number(tab.dataset.tab) === consoles.current : !onControl
  if (event.key === 'ArrowUp' && ownKey('up')) return event.preventDefault()
  if (event.key === 'y' && answer()) return event.preventDefault()
  if (event.key === 'Enter' && inConsole && ownKey('enter')) return event.preventDefault()
  const move = event.key === 'ArrowRight' ? 1 : event.key === 'ArrowLeft' ? -1 : 0
  if (!move) return
  event.preventDefault()
  go(index + move)
})
/** Escape closes the manager or the help, as in the program. */
document.addEventListener('keydown', (event) => {
  const below = event.key === 'Escape' ? consoles.closePopup() : null
  if (below !== null) tellConsole(below)
})
WIDE.addEventListener('change', load)

mark(0)
// No film: the page rests at the end of the first step, and Play goes on with the second.
if (CALM.matches) stage.after(0)
else clock.play()
untouched = !CALM.matches
load().then(() => {
  window.setInterval(() => {
    consoles.paintScreen()
    stage.paint()
  }, TICK_MS)
  if (!waiting) return
  stage.before(0)
  root.classList.remove('opening')
  // The film starts when the visitor can see the terminal it plays in.
  whenSeen(find('.desk'), SEEN, () => {
    if (!waiting) return
    setPlaying(true)
    run(0)
  })
})
