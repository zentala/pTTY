/**
 * The guided demo of the first page: five steps, and the value comes first. Every
 * screen is recorded from the real program (src/data/stage-*.json, made by
 * capture/capture.py): a new server with four consoles awake and six asleep.
 */
import type { IconName } from './icons'
import { frameAt, type Console, type Recording } from './screens'

export const PACKAGES = 480
/** The page opens on an upgrade that already runs. */
export const OPENING_SECOND = 30
/** From this window width the demo shows the wide recording. */
export const WIDE_QUERY = '(min-width: 55rem)'
export const WIDE_COLS = 120
export const NARROW_COLS = 48
/** What the server box calls a console with only a shell, and one that has not started. */
export const SHELL = 'bash'
export const ASLEEP = 'asleep'

export interface Step {
  name: string
  say: string
  /** Keys pressed together, or a command typed on the laptop, or an icon. */
  keys?: string[]
  command?: string
  icon?: IconName
  /** The laptop connects, loses the connection, or opens this console. */
  act: 'connect' | 'cut' | number
}

export const STEPS: Step[] = [
  { name: 'Connect', command: 'ssh -t server ptty', say: 'One command opens console 1. A system upgrade runs there.', act: 'connect' },
  { name: 'SSH drops', icon: 'cut', say: 'The Wi-Fi is gone. Look at the server: the upgrade goes on.', act: 'cut' },
  { name: 'Come back', command: 'ssh -t server ptty', say: 'The same command. Console 1 again, and the upgrade never stopped.', act: 'connect' },
  { name: 'Switch', keys: ['Ctrl', 'F2'], say: 'Ten consoles, one key each. Amber means: this one waits for you.', act: 2 },
  { name: 'Wake', keys: ['Ctrl', 'F5'], say: 'A dark tab is a sleeping console. It starts when you go to it.', act: 5 },
]

const SLEEPER: Omit<Console, 'n'> = { program: '', state: 'asleep', about: 'it was asleep, and you started it' }

/** A new server: setup starts four consoles, six sleep. Console 2 has rung the bell. */
export const STAGE_CONSOLES: Console[] = [
  { n: 1, program: 'apt', state: 'here', about: 'a system upgrade' },
  { n: 2, program: 'codex', state: 'needs-you', about: 'an agent asks before it migrates the database' },
  { n: 3, program: 'bash', state: 'idle', about: 'a shell that waits for a command' },
  { n: 4, program: 'vite', state: 'running', about: 'a dev server' },
  ...[5, 6, 7, 8, 9, 10].map((n) => ({ n, ...SLEEPER })),
]

/** Packages done at a moment on the server's clock, read from the recorded screen of console 1. */
export function packagesDone(recording: Recording, second: number) {
  const rows = frameAt(recording.screens['1']!, second).map((row) => recording.lines[row])
  const meter = new RegExp(`(\\d+) of ${PACKAGES}`).exec(rows.join('\n'))
  return meter ? Number(meter[1]) : 0
}
