/**
 * The guided demo of the first page: five steps, one idea each.
 *
 * CAVEAT: console 1 is a STAND-IN. Its lines (`upgradeRows`) are written by hand,
 * because no recording of a system upgrade exists yet. Everything else on the
 * stage is cut from the recordings in src/data. While `STAND_IN` is true the page
 * says that the picture is simplified. TODO(coordinator): record console 1 running
 * the staged upgrade at 48 columns, feed it in Tour.astro, set STAND_IN to false.
 */
import type { IconName } from './icons'
import type { State } from './screens'

export const STAND_IN = true
export const STAGE_COLS = 48
export const STAGE_ROWS = 7
export const PACKAGES = 480
const DONE_AT_START = 96
const PER_SECOND = 3.2
const METER_CELLS = 30

export type Scene = 'upgrade' | 'question' | 'fresh' | 'blank' | 'lost'

/** What a step does to the stage, a moment after its caption appears. */
export interface Step {
  name: string
  say: string
  /** Keys pressed together, or a command typed on the laptop, or neither. */
  keys?: string[]
  command?: string
  icon?: IconName
  /** The console that opens. Missing: the connection is cut. */
  open?: number
  scene: Scene
  /** The tab to look at before anything happens. */
  watch?: number
}

export const STEPS: Step[] = [
  { name: 'Connect', command: 'ssh -t server ptty', say: 'One command opens console 1. A system upgrade runs there.', open: 1, scene: 'upgrade' },
  { name: 'Switch', keys: ['Ctrl', 'F2'], say: 'One key per console. Amber means: this one waits for you.', open: 2, scene: 'question', watch: 2 },
  { name: 'Wake', keys: ['Ctrl', 'F5'], say: 'A dark tab is a sleeping console. It starts when you go to it.', open: 5, scene: 'fresh', watch: 5 },
  { name: 'Lose the connection', icon: 'cut', say: 'The Wi-Fi is gone. The server keeps working.', scene: 'lost' },
  { name: 'Come back', command: 'ssh -t server ptty', say: 'Same command, same console. The upgrade never stopped.', open: 1, scene: 'upgrade' },
]

/** A new server: four consoles run, six sleep. Console 2 has rung the bell. */
export const FIRST_TABS: State[] = ['here', 'needs-you', 'idle', 'running', 'asleep', 'asleep', 'asleep', 'asleep', 'asleep', 'asleep']

/** Consoles with a program in them: the upgrade, the agent, a dev server. */
const BUSY = new Set([1, 2, 4])

/** The tabs after the visitor went to `open`. A console that was looked at no longer needs you; a woken one stays awake. */
export function tabsAfter(tabs: State[], open: number): State[] {
  return tabs.map((state, i) => {
    if (i === open - 1) return 'here'
    if (state !== 'here') return state
    return BUSY.has(i + 1) ? 'running' : 'idle'
  })
}

/** Packages done after so many seconds on the server's clock. */
export function packagesDone(seconds: number) {
  return Math.min(PACKAGES, DONE_AT_START + Math.floor(seconds * PER_SECOND))
}

/** STAND-IN: console 1 as HTML rows, in the colours of terminal.css. */
export function upgradeRows(done: number): string[] {
  const cells = Math.round((done / PACKAGES) * METER_CELLS)
  const meter = `<i class="f114">${'#'.repeat(cells)}</i><i class="f242">${'-'.repeat(METER_CELLS - cells)}</i>`
  const rows = ['dev@server:~$ sudo apt full-upgrade', '', '  Upgrading the system', `  ${meter}  ${done} of ${PACKAGES}`]
  if (done >= PACKAGES) rows.push('', 'dev@server:~$ ')
  return [...rows, ...Array<string>(STAGE_ROWS).fill('')].slice(0, STAGE_ROWS)
}
