/**
 * The stage of the demo: it plays the film of a step beat by beat, and keeps the
 * wire, the server box and the keys beside the steps in line with the consoles.
 */
import { ASLEEP, PACKAGES, packagesDone, SHELL, STAGE_CONSOLES, STEPS, type Beat, type Step } from '../lib/demo'
import type { Recording } from '../lib/screens'
import type { Clock } from './clock'
import type { Consoles } from './consoles'

const TYPE_MS = 75
const KEY_DOWN_MS = 320
/** How long the laptop waits for the connection: as long as on the recorded stage. */
const DIAL_MS = 1200
const SHOWN_ON_KEYS = new Set(['here', 'needs-you', 'asleep'])

export class Stage {
  private timers: number[] = []
  /** Enter was pressed, and the connection is not there yet. */
  dialing = false

  constructor(
    private readonly root: HTMLElement,
    private readonly clock: Clock,
    private readonly consoles: Consoles,
    private readonly recording: () => Recording | undefined,
  ) {}

  private all<T extends HTMLElement>(selector: string) {
    return [...this.root.querySelectorAll<T>(selector)]
  }

  private at(ms: number, act: () => void) {
    this.timers.push(window.setTimeout(act, ms))
  }

  private stop() {
    this.timers.forEach((timer) => window.clearTimeout(timer))
    this.timers = []
    this.all('.steps .key.down').forEach((key) => key.classList.remove('down'))
  }

  /** The visitor took over: the film stops, and what was halfway is finished. */
  halt() {
    this.stop()
    if (this.dialing) this.connect()
    else if (this.consoles.frozen) this.consoles.cut('again')
    this.paint()
  }

  /** The stage as step `i` finds it. */
  before(i: number) {
    this.clear()
    STEPS.slice(0, i).forEach((step) => this.finish(step))
    if (i === 0) this.consoles.cut('typing')
    this.typed(STEPS[i]!.command ? 0 : null)
    this.paint()
  }

  /** The stage as step `i` leaves it. */
  after(i: number) {
    this.clear()
    STEPS.slice(0, i + 1).forEach((step) => this.finish(step))
    this.typed(null)
    this.paint()
  }

  /** The film of step `i`. */
  play(i: number) {
    this.before(i)
    for (const beat of STEPS[i]!.beats) this.at(beat[0], () => this.perform(beat, STEPS[i]!))
  }

  private clear() {
    this.stop()
    this.dialing = false
    this.root.classList.remove('closed')
    this.consoles.reset()
  }

  private finish(step: Step) {
    if (step.end === 'cut') this.consoles.cut('again')
    else if (step.end === 'connect') this.consoles.connect()
    else step.end.forEach((n) => this.consoles.open(n, true))
  }

  private perform([, verb, what]: Beat, step: Step) {
    const consoles = this.consoles
    if (verb === 'type') this.type()
    else if (verb === 'recall') this.recall(step.command!.length)
    else if (verb === 'enter') this.enter()
    else if (verb === 'connect') this.connect()
    else if (verb === 'cut') consoles.freeze()
    else if (verb === 'drop') consoles.cut('again')
    else if (verb === 'open') consoles.open(what as number)
    else if (verb === 'answer') consoles.answer(what as number)
    else this.key(what as string, verb)
    this.paint()
  }

  /** One recorded frame for every key of the command. */
  private type() {
    const keys = this.consoles.frames - 2
    for (let n = 1; n <= keys; n++) {
      this.at(n * TYPE_MS, () => {
        this.consoles.cut('typing', n)
        this.typed(n)
      })
    }
  }

  private recall(length: number) {
    this.consoles.cut(this.consoles.away, 1)
    this.typed(length)
  }

  private enter() {
    this.consoles.cut(this.consoles.away, this.consoles.frames - 1)
    this.dialing = true
  }

  private connect() {
    this.dialing = false
    this.root.classList.remove('closed')
    this.typed(null)
    this.consoles.connect()
  }

  /** How much of the command beside the step is written; null shows it whole, without a cursor. */
  private typed(count: number | null) {
    this.root.toggleAttribute('data-typing', count !== null)
    if (count === null) this.root.style.removeProperty('--typed')
    else this.root.style.setProperty('--typed', String(count))
  }

  private key(name: string, verb: 'press' | 'hold' | 'release') {
    const key = this.all('.steps li:has([aria-current]) .key').find((cap) => cap.textContent === name)
    if (!key) return
    key.classList.toggle('down', verb !== 'release')
    if (verb === 'press') this.at(KEY_DOWN_MS, () => key.classList.remove('down'))
  }

  /** The visitor closed the terminal window. The server does not notice. */
  close() {
    this.halt()
    this.consoles.cut('fresh')
    this.root.classList.add('closed')
    this.paint()
  }

  reopen() {
    this.root.classList.remove('closed')
  }

  /**
   * The visitor's own key on a laptop without a connection: arrow up brings the
   * command back, Enter runs it. Returns what to say, or null if the key did nothing.
   */
  nudge(key: 'up' | 'enter' | 'any', connected: () => void) {
    const consoles = this.consoles
    if (!consoles.offline || this.dialing) return null
    if (consoles.frame === 0) {
      if (key === 'enter') return null
      this.recall(0)
      this.typed(null)
      this.paint()
      return 'The command is back. Enter connects.'
    }
    if (key === 'up') return null
    this.enter()
    this.paint()
    this.at(DIAL_MS, () => {
      this.connect()
      this.paint()
      connected()
    })
    return 'Connecting.'
  }

  /** The wire, the server box, and the function keys beside the steps. */
  paint() {
    const consoles = this.consoles
    this.root.dataset.wire = this.dialing ? 'dial' : consoles.offline || consoles.frozen ? 'off' : 'on'
    this.root.classList.toggle('frozen', consoles.frozen)
    this.root.classList.toggle('lost', !this.dialing && (consoles.frozen || (consoles.offline && consoles.away !== 'typing')))
    this.all('[data-slot]').forEach((slot, i) => {
      const state = (slot.dataset.state = consoles.onServer(i + 1))
      slot.querySelector('[data-name]')!.textContent = state === 'asleep' ? ASLEEP : STAGE_CONSOLES[i]!.program || SHELL
    })
    for (const key of this.all('.steps .key')) {
      const state = /^F\d+$/.test(key.textContent!) ? consoles.state(Number(key.textContent!.slice(1))) : ''
      if (SHOWN_ON_KEYS.has(state)) key.dataset.state = state
      else delete key.dataset.state
    }
    const recording = this.recording()
    if (!recording) return
    const done = packagesDone(recording, this.clock.now())
    this.root.querySelector<HTMLElement>('[data-meter]')!.style.width = `${(done / PACKAGES) * 100}%`
    this.root.querySelector('[data-count]')!.textContent = String(done)
  }
}
