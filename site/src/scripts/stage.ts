/**
 * The guided demo of the first page. A step shows its caption and its keys first;
 * a moment later it acts on the stage. The server's meter never waits for a step.
 */
import recorded from '../data/stage.json'
import type { Recording, State } from '../lib/screens'
import { FIRST_TABS, OPENING_SECOND, packagesDone, PACKAGES, sceneRows, STEPS, tabsAfter, type Scene } from '../lib/tour'
import { Clock } from './clock'

const STEP_MS = 4800
const LEAD_MS = 1400
const WAKE_MS = 800
const KEY_DOWN_MS = 320
const TICK_MS = 500
const CALM = window.matchMedia('(prefers-reduced-motion: reduce)')

const root = document.querySelector<HTMLElement>('[data-tour]')!
const find = <T extends HTMLElement>(selector: string) => root.querySelector<T>(selector)!
const stage = find('[data-stage]')
const screen = find('[data-screen]')
const playButton = find('[data-play]')
const say = find('[data-say]')
const buttons = [...root.querySelectorAll<HTMLButtonElement>('[data-step]')]
const rowElements = [...root.querySelectorAll<HTMLElement>('.row')]
const tabElements = [...root.querySelectorAll<HTMLElement>('[data-tab]')]
const recording = recorded as unknown as Recording
/** The HTML each row shows now, so that a tick replaces only rows that changed. */
const shown = sceneRows(recording, 'upgrade', OPENING_SECOND)

const clock = new Clock(OPENING_SECOND)
let index = 0
let scene: Scene = 'upgrade'
let tabs: State[] = FIRST_TABS
let online = true
let playing = false
let timer: number | undefined

/** The tabs as they are when step `i` begins: every earlier step has happened. */
function tabsBefore(i: number) {
  return STEPS.slice(1, i).reduce((now, step) => (step.open ? tabsAfter(now, step.open) : now), FIRST_TABS)
}

function paint() {
  const second = clock.now()
  const done = packagesDone(recording, second)
  const rows = sceneRows(recording, scene, second)
  rowElements.forEach((row, i) => {
    if (shown[i] !== rows[i]) row.innerHTML = shown[i] = rows[i]!
  })
  // A console that starts shows a grey tab until its prompt is there.
  tabElements.forEach((tab, i) => (tab.dataset.state = scene === 'waking' && tabs[i] === 'here' ? 'waking' : tabs[i]))
  stage.classList.toggle('offline', !online)
  find('[data-meter]').style.width = `${(done / PACKAGES) * 100}%`
  find('[data-count]').textContent = String(done)
}

function pressKeys(button: HTMLElement) {
  const caps = button.querySelectorAll('.cap, code')
  caps.forEach((cap) => cap.classList.add('down'))
  window.setTimeout(() => caps.forEach((cap) => cap.classList.remove('down')), KEY_DOWN_MS)
}

/** The step happens on the stage. */
function act(i: number) {
  const step = STEPS[i]!
  pressKeys(buttons[i]!)
  delete stage.dataset.look
  tabElements.forEach((tab) => tab.classList.remove('watch'))
  online = step.open !== undefined
  if (step.open) tabs = tabsAfter(tabsBefore(i), step.open)
  const wakes = step.scene === 'fresh' && !CALM.matches
  scene = wakes ? 'waking' : step.scene
  paint()
  if (wakes) window.setTimeout(() => wake(i), WAKE_MS)
}

/** A sleeping console has started: its prompt appears, unless the visitor has moved on. */
function wake(i: number) {
  if (index !== i) return
  scene = 'fresh'
  paint()
}

/** Show a step: caption and keys now, the action after `lead` milliseconds. */
function show(i: number, lead: number) {
  window.clearTimeout(timer)
  index = i
  const step = STEPS[i]!
  buttons.forEach((button, n) => (n === i ? button.setAttribute('aria-current', 'step') : button.removeAttribute('aria-current')))
  say.textContent = `${step.name}. ${step.say}`
  screen.setAttribute('aria-label', `A small terminal. ${step.say}`)
  const before = STEPS[i - 1]
  online = before?.open !== undefined
  scene = before?.scene ?? 'laptop'
  tabs = tabsBefore(i)
  paint()
  if (step.watch) {
    stage.dataset.look = 'bar'
    tabElements[step.watch - 1]!.classList.add('watch')
  }
  timer = window.setTimeout(() => {
    act(i)
    if (playing) timer = window.setTimeout(next, STEP_MS - lead)
  }, lead)
}

function next() {
  if (index + 1 < STEPS.length) show(index + 1, LEAD_MS)
  else setPlaying(false)
}

function setPlaying(now: boolean) {
  playing = now
  const ended = index === STEPS.length - 1
  playButton.dataset.state = now ? 'pause' : ended ? 'replay' : 'play'
  if (now) clock.play()
  else {
    clock.pause()
    window.clearTimeout(timer)
  }
}

playButton.addEventListener('click', () => {
  if (playing) return setPlaying(false)
  const ended = index === STEPS.length - 1
  setPlaying(true)
  if (ended) show(0, LEAD_MS)
  else timer = window.setTimeout(next, LEAD_MS)
})
for (const button of buttons) {
  button.addEventListener('click', () => {
    setPlaying(false)
    if (!CALM.matches) clock.play()
    show(Number(button.dataset.step), CALM.matches ? 0 : LEAD_MS / 2)
    playButton.dataset.state = 'play'
  })
}

setPlaying(!CALM.matches)
if (playing) timer = window.setTimeout(next, STEP_MS)
window.setInterval(paint, TICK_MS)
