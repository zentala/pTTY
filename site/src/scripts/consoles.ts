/** Which console is open, what state each tab is in, and what the screen shows. */
import { CONSOLES, frameAt, STATE_NAMES, type Recording, type State } from '../lib/screens'
import type { Clock } from './clock'

const SHELL = 'bash'
const POPUPS = new Set([11, 12])

export class Consoles {
  offline = false
  private current = 1
  private popup: number | null = null
  private readonly bell = new Set(CONSOLES.filter((c) => c.state === 'needs-you').map((c) => c.n))
  private readonly asleep = new Set(CONSOLES.filter((c) => c.state === 'asleep').map((c) => c.n))

  constructor(
    private readonly root: HTMLElement,
    private readonly clock: Clock,
    private readonly recording: () => Recording | undefined,
  ) {}

  open(n: number) {
    if (this.offline) return
    this.popup = POPUPS.has(n) ? n : null
    if (!this.popup) {
      this.current = n
      this.bell.delete(n)
      this.asleep.delete(n)
    }
    this.paint()
  }

  cut() {
    this.offline = true
    this.popup = null
    this.paint()
  }

  /** The ssh command of the page attaches console 1, as the alias in the README does. */
  connect() {
    this.offline = false
    this.open(1)
  }

  describe(n: number) {
    if (n === 11) return 'The manager: what runs in every console.'
    if (n === 12) return 'Help: every key on one page.'
    return `Console ${n}: ${CONSOLES[n - 1]!.about}.`
  }

  paint() {
    this.root.classList.toggle('offline', this.offline)
    for (const tab of this.root.querySelectorAll<HTMLElement>('[data-tab]')) {
      const n = Number(tab.dataset.tab)
      if (!POPUPS.has(n)) tab.dataset.state = this.state(n)
    }
    for (const key of this.root.querySelectorAll<HTMLElement>('[data-key]')) this.paintKey(key)
    this.paintScreen()
  }

  /** Replace only the rows that changed, so a selection in the rest survives. */
  paintScreen() {
    const recording = this.recording()
    if (!recording) return
    const name = this.offline ? 'drop' : String(this.popup ?? this.current)
    const rows = frameAt(recording.screens[name]!, this.clock.now())
    this.root.querySelectorAll<HTMLElement>(`[data-cols='${recording.cols}'] .row`).forEach((row, i) => {
      const line = recording.lines[rows[i]!]!
      if (row.dataset.line === String(rows[i])) return
      row.dataset.line = String(rows[i])
      row.innerHTML = line
    })
    this.root.querySelectorAll('[role=img]').forEach((screen) => {
      screen.setAttribute('aria-label', `Terminal. ${this.offline ? 'Connection lost' : this.describe(this.popup ?? this.current)}`)
    })
  }

  private paintKey(key: HTMLElement) {
    const n = Number(key.dataset.key)
    const pressed = !this.offline && n === (this.popup ?? this.current)
    key.setAttribute('aria-pressed', String(pressed))
    key.setAttribute('aria-disabled', String(this.offline))
    if (POPUPS.has(n)) {
      if (pressed) key.dataset.state = 'here'
      else delete key.dataset.state
      return
    }
    const state = this.state(n)
    key.dataset.state = state === 'here' && !pressed ? 'running' : state
    const what = key.querySelector('[data-what]')
    if (what) what.textContent = state === 'here' ? this.program(n) || SHELL : state === 'running' ? this.program(n) : STATE_NAMES[state]
  }

  private program(n: number) {
    return CONSOLES[n - 1]!.program
  }

  private state(n: number): State {
    if (n === this.current && !this.offline) return 'here'
    if (this.bell.has(n)) return 'needs-you'
    if (this.asleep.has(n)) return 'asleep'
    return ['', SHELL].includes(this.program(n)) ? 'idle' : 'running'
  }
}
