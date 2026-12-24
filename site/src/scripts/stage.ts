/**
 * The stage of the demo: it plays the film of a step beat by beat, with the
 * sentence that belongs to each moment. What stands around the terminal is
 * drawn by stage-paint.ts.
 */
import { STEPS, type Beat, type Step } from '../lib/demo'
import { DIAL_MS, LINE, TYPE_MS } from '../lib/line'
import type { Recording } from '../lib/screens'
import type { Clock } from './clock'
import type { Consoles } from './consoles'
import { paintStage } from './stage-paint'

const KEY_DOWN_MS = 320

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
    this.say(i, 0)
    this.paint()
  }

  /** The stage as step `i` leaves it. */
  after(i: number) {
    this.clear()
    STEPS.slice(0, i + 1).forEach((step) => this.finish(step))
    this.typed(null)
    this.say(i, STEPS[i]!.says.length - 1)
    this.paint()
  }

  /** The film of step `i`. */
  play(i: number) {
    this.before(i)
    for (const beat of STEPS[i]!.beats) this.at(beat[0], () => this.perform(beat, i))
  }

  /** Sentence `phase` of step `i`: on the page, and for a screen reader. */
  private say(i: number, phase: number) {
    this.all(`[data-says='${i}'] .say`).forEach((sentence, n) => sentence.toggleAttribute('data-on', n === phase))
    this.root.querySelector('[data-say]')!.textContent = `${STEPS[i]!.name}. ${STEPS[i]!.says[phase]}`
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

  private perform([, verb, what]: Beat, i: number) {
    const consoles = this.consoles
    if (verb === 'type') this.type()
    else if (verb === 'say') this.say(i, what as number)
    else if (verb === 'recall') this.recall(STEPS[i]!.command!.length)
    else if (verb === 'enter') this.enter()
    else if (verb === 'connect') this.connect()
    else if (verb === 'cut') consoles.freeze()
    else if (verb === 'drop') consoles.cut('again')
    else if (verb === 'open') consoles.open(what as number)
    else if (verb === 'answer') consoles.answer(what as number)
    else this.key(what as string, verb as 'press' | 'hold' | 'release')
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
    return `${LINE.dial}.`
  }

  /** The line, the wire, the server box, and the function keys beside the steps. */
  paint() {
    paintStage(this.root, this.consoles, this.clock, this.recording(), this.dialing)
  }
}
