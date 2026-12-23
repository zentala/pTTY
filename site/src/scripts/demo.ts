/**
 * The guided demo of the first page. A step shows its sentence and its keys first;
 * a moment later it acts on the terminal. The visitor can also click every tab.
 * The server's meter never waits for a step.
 */
import { ASLEEP, OPENING_SECOND, packagesDone, PACKAGES, SHELL, STAGE_CONSOLES, STEPS, type Step } from '../lib/demo'
import { NARROW_COLS, WIDE_COLS, WIDE_QUERY, type Recording } from '../lib/screens'
import { Clock } from './clock'
import { Consoles } from './consoles'

/** As long as the animation of `.fill` in Steps.astro. */
const STEP_MS = 4800
const LEAD_MS = 1300
const KEY_DOWN_MS = 320
const TICK_MS = 400
/** What a click moves the server's clock by, for a visitor who asked for no motion. */
const CALM_SKIP_S = 12
const CALM = window.matchMedia('(prefers-reduced-motion: reduce)')
const WIDE = window.matchMedia(WIDE_QUERY)

const root = document.querySelector<HTMLElement>('[data-demo]')!
const find = <T extends HTMLElement>(selector: string) => root.querySelector<T>(selector)!
const all = <T extends HTMLElement>(selector: string) => [...root.querySelectorAll<T>(selector)]
const stepButtons = all<HTMLButtonElement>('[data-step]')
const [playButton, prevButton, nextButton] = ['[data-play]', '[data-prev]', '[data-next]'].map((s) => find<HTMLButtonElement>(s))
const free = find('[data-free]')
const say = find('[data-say]')

const recordings = new Map<number, Recording>()
const columns = () => (WIDE.matches ? WIDE_COLS : NARROW_COLS)
const clock = new Clock(OPENING_SECOND)
const consoles = new Consoles(root, clock, () => recordings.get(columns()), STAGE_CONSOLES)
let index = 0
let playing = false
/** Waits for the action of the step on show, and for the next step of the automatic run. */
let actTimer: number | undefined
let runTimer: number | undefined

/** The server box: what every console does there, and how far the upgrade is. */
function paintServer() {
  all('[data-slot]').forEach((slot, i) => {
    const state = (slot.dataset.state = consoles.onServer(i + 1))
    slot.querySelector('[data-name]')!.textContent = state === 'asleep' ? ASLEEP : STAGE_CONSOLES[i]!.program || SHELL
  })
  const recording = recordings.get(columns())
  if (!recording) return
  const done = packagesDone(recording, clock.now())
  find('[data-meter]').style.width = `${(done / PACKAGES) * 100}%`
  find('[data-count]').textContent = String(done)
}

function apply(step: Step, quiet: boolean) {
  if (step.act === 'cut') consoles.cut()
  else if (step.act === 'connect') consoles.connect()
  else consoles.open(step.act, quiet)
}

/** The step happens: its keys go down and the terminal changes. */
function act(i: number) {
  const keys = stepButtons[i]!.parentElement!.querySelectorAll('.key, code')
  keys.forEach((key) => key.classList.add('down'))
  window.setTimeout(() => keys.forEach((key) => key.classList.remove('down')), KEY_DOWN_MS)
  if (CALM.matches) clock.skip(CALM_SKIP_S)
  apply(STEPS[i]!, false)
  paintServer()
}

/** Show a step: the stage as it was before it, its sentence and keys now, the action after `lead` milliseconds. */
function show(i: number, lead: number) {
  window.clearTimeout(actTimer)
  index = i
  delete root.dataset.exploring
  stepButtons.forEach((button, n) => {
    button.toggleAttribute('data-done', n < i)
    if (n === i) button.setAttribute('aria-current', 'step')
    else button.removeAttribute('aria-current')
  })
  prevButton.disabled = i === 0
  nextButton.disabled = i === STEPS.length - 1
  say.textContent = `${STEPS[i]!.name}. ${STEPS[i]!.say}`
  consoles.reset()
  if (i === 0) consoles.cut('laptop')
  else STEPS.slice(0, i).forEach((step) => apply(step, true))
  paintServer()
  if (lead === 0) return act(i)
  actTimer = window.setTimeout(() => act(i), lead)
}

/** The automatic run: one step after another, once. */
function run() {
  if (index === STEPS.length - 1) return setPlaying(false)
  show(index + 1, LEAD_MS)
  runTimer = window.setTimeout(run, STEP_MS)
}

function setPlaying(now: boolean) {
  playing = now
  root.toggleAttribute('data-playing', now)
  playButton.dataset.state = now ? 'pause' : index === STEPS.length - 1 ? 'replay' : 'play'
  if (now) return clock.play()
  clock.pause()
  window.clearTimeout(runTimer)
}

/** The visitor chose a step: the run stops, the server's clock goes on. */
function go(i: number) {
  if (i < 0 || i >= STEPS.length) return
  setPlaying(false)
  if (!CALM.matches) clock.play()
  show(i, CALM.matches ? 0 : LEAD_MS / 2)
  playButton.dataset.state = 'play'
}

/** The visitor clicked a tab of the terminal: that console opens, as in pTTY. */
function explore(n: number) {
  setPlaying(false)
  if (!CALM.matches) clock.play()
  consoles.open(n)
  root.dataset.exploring = ''
  free.textContent = say.textContent = consoles.describe(n)
  playButton.dataset.state = 'play'
  paintServer()
}

async function load() {
  const cols = columns()
  if (!recordings.has(cols)) recordings.set(cols, await (await fetch(`/stage-${cols}.json`)).json())
  consoles.paint()
  paintServer()
}

playButton.addEventListener('click', () => {
  if (playing) return setPlaying(false)
  const ended = index === STEPS.length - 1
  setPlaying(true)
  if (ended) show(0, LEAD_MS)
  runTimer = window.setTimeout(run, ended ? STEP_MS : LEAD_MS)
})
prevButton.addEventListener('click', () => go(index - 1))
nextButton.addEventListener('click', () => go(index + 1))
root.addEventListener('click', (event) => {
  const hit = (event.target as Element).closest<HTMLElement>('[data-step], [data-tab]')
  if (hit?.dataset.step) go(Number(hit.dataset.step))
  else if (hit) explore(Number(hit.dataset.tab))
})
root.addEventListener('keydown', (event) => {
  if (event.altKey || event.ctrlKey || event.metaKey || event.shiftKey) return
  const move = event.key === 'ArrowRight' ? 1 : event.key === 'ArrowLeft' ? -1 : 0
  if (!move) return
  event.preventDefault()
  go(index + move)
})
/** Escape closes the manager or the help, as in the program. */
document.addEventListener('keydown', (event) => {
  const below = event.key === 'Escape' ? consoles.closePopup() : null
  if (below === null) return
  free.textContent = say.textContent = consoles.describe(below)
  paintServer()
})
WIDE.addEventListener('change', load)

prevButton.disabled = true
setPlaying(!CALM.matches)
if (playing) runTimer = window.setTimeout(run, STEP_MS)
load().then(() =>
  window.setInterval(() => {
    consoles.paintScreen()
    paintServer()
  }, TICK_MS),
)
