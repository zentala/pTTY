/** Which console is open, what state each tab is in, and what the screen shows. */
import { CONSOLES, frameAt, STATE_NAMES, type Console, type Recording, type State } from '../lib/screens'
import { tie } from '../lib/words'
import type { Clock } from './clock'

const SHELL = 'bash'
const MANAGER = 11
const HELP = 12
const POPUPS = new Set([MANAGER, HELP])
const POPUP_ENDS = '╰'
/** How long a sleeping console takes to show its prompt. */
const WAKE_MS = 800
const CALM = window.matchMedia('(prefers-reduced-motion: reduce)')

/**
 * What a laptop shows without a connection. `laptop` and `drop` are stills.
 * The others are films of its command line, frame by frame: the command typed,
 * brought back after a lost connection, and brought back in a new terminal.
 */
export type Away = 'laptop' | 'drop' | 'typing' | 'again' | 'fresh'

export class Consoles {
  offline = false
  current = 1
  away: Away = 'drop'
  /** Which frame of that screen is on show. */
  frame = 0
  /** The connection is gone and the laptop does not know yet: its picture stands still. */
  frozen = false
  private popup: number | null = null
  private waking: number | null = null
  private readonly bell = new Set<number>()
  private readonly asleep = new Set<number>()
  /** The server's second at which a console that waited was opened: its film starts there. */
  private readonly since = new Map<number, number>()

  constructor(
    private readonly root: HTMLElement,
    private readonly clock: Clock,
    private readonly recording: () => Recording | undefined,
    /** What runs in each console when the page opens. */
    private readonly consoles: Console[] = CONSOLES,
  ) {
    this.reset()
  }

  /** Back to how the page opened. Paints nothing. */
  reset() {
    this.offline = this.frozen = false
    this.frame = 0
    this.current = 1
    this.popup = this.waking = null
    this.since.clear()
    for (const [set, state] of [[this.bell, 'needs-you'], [this.asleep, 'asleep']] as const) {
      set.clear()
      for (const c of this.consoles) if (c.state === state) set.add(c.n)
    }
  }

  /** `quiet` opens a console as somebody left it: awake, and with its question answered long ago. */
  open(n: number, quiet = false) {
    if (this.offline || this.frozen) return
    this.popup = POPUPS.has(n) ? n : null
    if (!this.popup) {
      this.current = n
      if (this.bell.delete(n)) this.since.set(n, quiet ? -Infinity : this.clock.now())
      if (this.asleep.delete(n) && !CALM.matches && !quiet) this.wake(n)
    }
    this.paint()
  }

  /** A sleeping console starts in front of the visitor: an empty screen, then its prompt. */
  private wake(n: number) {
    this.waking = n
    window.setTimeout(() => {
      if (this.waking === n) this.waking = null
      this.paint()
    }, WAKE_MS)
  }

  /** The question of console `n` gets its answer now: its film jumps to the frame after the key. */
  answer(n: number) {
    const film = this.recording()?.screens[n]
    if (!film?.[1] || !this.since.has(n)) return
    this.since.set(n, Math.min(this.since.get(n)!, this.clock.now() - film[1][0]))
    this.paintScreen()
  }

  /** The laptop's own screen: no connection. */
  cut(away: Away = 'drop', frame = 0) {
    this.offline = true
    this.frozen = false
    this.away = away
    this.frame = frame
    this.popup = this.waking = null
    this.paint()
  }

  freeze() {
    this.frozen = true
  }

  /** How many frames the screen on show has. */
  get frames() {
    return this.recording()?.screens[this.away]?.length ?? 1
  }

  /** `ssh -t server ptty` opens the console used last, or console 1. */
  connect() {
    this.offline = this.frozen = false
    this.open(this.current)
  }

  /** Escape, as in the program. Returns the console below, or null if no popup was open. */
  closePopup() {
    if (!this.popup) return null
    this.open(this.current)
    return this.current
  }

  describe(n: number) {
    if (n === MANAGER) return 'The manager: what runs in every console. Escape or a tab closes it.'
    if (n === HELP) return 'Help: every key on one page. Escape or a tab closes it.'
    return tie(`Console ${n}: ${this.consoles[n - 1]!.about}.`)
  }

  paint() {
    this.root.classList.toggle('offline', this.offline)
    for (const tab of this.root.querySelectorAll<HTMLElement>('[data-tab]')) {
      const n = Number(tab.dataset.tab)
      tab.dataset.state = this.tabState(n)
    }
    for (const key of this.root.querySelectorAll<HTMLElement>('[data-key]')) this.paintKey(key)
    this.paintScreen()
  }

  /** Replace only the rows that changed, so a selection in the rest survives. */
  paintScreen() {
    const recording = this.recording()
    if (!recording || this.frozen) return
    const rows = this.rows(recording)
    this.root.querySelectorAll<HTMLElement>(`[data-cols='${recording.cols}'] .row`).forEach((row, i) => {
      const line = recording.lines[rows[i]!]!
      if (row.dataset.line === String(rows[i])) return
      row.dataset.line = String(rows[i])
      row.innerHTML = line
    })
    const cursor = this.offline ? this.shown(recording)[2] : undefined
    this.root.querySelectorAll<HTMLElement>('[role=img]').forEach((screen) => {
      screen.setAttribute('aria-label', `Terminal. ${this.offline ? 'No connection' : this.describe(this.popup ?? this.current)}`)
      screen.toggleAttribute('data-caret', cursor !== undefined)
      screen.style.setProperty('--cx', String(cursor?.[0] ?? 0))
      screen.style.setProperty('--cy', String(cursor?.[1] ?? 0))
    })
  }

  /** The frame of the laptop's own screen that is on show. */
  private shown(recording: Recording) {
    const film = recording.screens[this.away]!
    return film[Math.min(this.frame, film.length - 1)]!
  }

  /** The bar: an open tool is lit, the console under it keeps only its colour, a starting console is grey. */
  private tabState(n: number) {
    if (POPUPS.has(n)) return n === this.popup ? 'here' : 'tool'
    const state = this.state(n)
    if (state !== 'here') return state
    if (n === this.waking) return 'waking'
    return this.popup ? 'under' : 'here'
  }

  private rows(recording: Recording) {
    const frame = (name: string | number) =>
      frameAt(recording.screens[name]!, this.clock.now() - (this.since.get(Number(name)) ?? 0))
    if (this.offline) return this.shown(recording)[1]
    if (this.waking && !this.popup) return frame(this.current).map(() => recording.lines.indexOf(''))
    if (!this.popup) return frame(this.current)
    const rows = [...frame(this.popup)]
    if (this.popup === MANAGER) {
      const { top, here, seen } = recording.list
      for (const { n } of this.consoles) {
        if (n === this.current) rows[top + n - 1] = here[n - 1]!
        else if (!this.bell.has(n) && !this.asleep.has(n)) rows[top + n - 1] = seen[n - 1]!
      }
      return rows
    }
    // The help is shorter than the screen: below it you see the console you came from.
    const end = rows.findIndex((row) => recording.lines[row]!.includes(POPUP_ENDS)) + 1
    return [...rows.slice(0, end), ...frame(this.current).slice(end)]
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
    return this.consoles[n - 1]!.program
  }

  /** What the bar shows for a console. */
  state(n: number): State {
    return n === this.current && !this.offline ? 'here' : this.onServer(n)
  }

  /** What a console does on the server, whoever looks at it. */
  onServer(n: number): Exclude<State, 'here'> {
    if (this.bell.has(n)) return 'needs-you'
    if (this.asleep.has(n)) return 'asleep'
    return ['', SHELL].includes(this.program(n)) ? 'idle' : 'running'
  }
}
