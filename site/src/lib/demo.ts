/**
 * The guided demo of the first page: five steps, told as a small film in which
 * nothing happens without a cause. Every screen is recorded from the real program
 * (src/data/stage-*.json, made by capture/capture.py): a new server with four
 * consoles awake and six asleep.
 */
import type { IconName } from './icons'
import { DIAL_MS } from './line'
import { CONNECT } from './links'
import { AGENT_ANSWERED, frameAt, type Console, type Recording } from './screens'

export const PACKAGES = 480
/** The page opens on an upgrade that already runs. */
export const OPENING_SECOND = 30
/** What the server box calls a console that has not started, and one that starts at this moment. */
export const ASLEEP = 'asleep'
export const WAKING = 'waking up'

/**
 * One thing that happens, so many milliseconds into its step. `type`, `recall`
 * and `enter` are the laptop's command line; `cut` breaks the connection and
 * `drop` is the moment the laptop notices; a key is pressed, held or released;
 * a console is opened, or the question in it gets its answer; `say` shows the
 * next sentence of the step.
 */
export type Beat =
  | [at: number, verb: 'type' | 'recall' | 'enter' | 'connect' | 'cut' | 'drop']
  | [at: number, verb: 'press' | 'hold' | 'release', key: string]
  | [at: number, verb: 'open' | 'answer' | 'say', what: number]

export interface Step {
  name: string
  /** The sentences of the step, in the order a `say` beat shows them. The first one opens the step. */
  says: string[]
  /** A command typed on the laptop, keys, or an icon. */
  command?: string
  keys?: string[]
  /** A key pressed after those, drawn apart from them. */
  then?: string[]
  icon?: IconName
  /** How long the step stays in the automatic run: as long as its content needs. */
  ms: number
  beats: Beat[]
  /** What the step leaves behind: a connection, none, or these consoles opened in turn. */
  end: 'connect' | 'cut' | number[]
}

/** When the film presses Enter in its first step: after the last key of the command. */
const ENTER_AT = 2500

export const STEPS: Step[] = [
  {
    name: 'Connect',
    command: CONNECT,
    keys: ['Enter'],
    says: ['Type one command on your computer.', 'Connected. pTTY opens console 1, where a system upgrade runs.'],
    ms: 8000,
    beats: [[900, 'type'], [ENTER_AT, 'press', 'Enter'], [ENTER_AT, 'enter'], [ENTER_AT + DIAL_MS, 'connect'], [ENTER_AT + DIAL_MS, 'say', 1]],
    end: 'connect',
  },
  {
    name: 'SSH drops',
    icon: 'cut',
    says: ['The Wi-Fi is gone. Nothing is lost: on the server the upgrade goes on.'],
    ms: 6800,
    // The line goes as the sentence says so; the laptop notices two seconds later.
    beats: [[300, 'cut'], [2300, 'drop']],
    end: 'cut',
  },
  {
    name: 'Come back',
    command: CONNECT,
    keys: ['↑', 'Enter'],
    says: ['Arrow up brings the command back, Enter runs it.', 'Connected again. Console 1, and the upgrade never stopped.'],
    ms: 7600,
    beats: [[1000, 'press', '↑'], [1000, 'recall'], [2200, 'press', 'Enter'], [2200, 'enter'], [2200 + DIAL_MS, 'connect'], [2200 + DIAL_MS, 'say', 1]],
    end: 'connect',
  },
  {
    name: 'Switch',
    keys: ['Ctrl', 'F2', 'F3', 'F4'],
    then: ['Enter'],
    says: [
      'You stay connected and switch consoles. Amber means: an agent waits for you.',
      'Console 2. The agent asks, and waits for an answer.',
      'This film presses Enter for you. The agent has its yes and works on.',
      'Every console has its own key: Ctrl+F3, Ctrl+F4.',
    ],
    ms: 18600,
    beats: [
      [3400, 'hold', 'Ctrl'], [4000, 'press', 'F2'], [4000, 'open', 2], [4000, 'say', 1], [4800, 'release', 'Ctrl'],
      [8000, 'hold', 'Enter'], [8000, 'answer', 2], [8000, 'say', 2], [8700, 'release', 'Enter'],
      [12800, 'hold', 'Ctrl'], [13500, 'press', 'F3'], [13500, 'open', 3], [13500, 'say', 3],
      [15800, 'press', 'F4'], [15800, 'open', 4], [17000, 'release', 'Ctrl'],
    ],
    end: [2, 3, 4],
  },
  {
    name: 'Wake',
    keys: ['Ctrl', 'F5'],
    says: ['A dark tab is a sleeping console. It starts when you go to it.'],
    ms: 6400,
    beats: [[900, 'hold', 'Ctrl'], [1500, 'press', 'F5'], [1500, 'open', 5], [2600, 'release', 'Ctrl']],
    end: [5],
  },
]

const SLEEPER: Omit<Console, 'n'> = { program: '', state: 'asleep', about: 'it was asleep, and you started it' }

/** A new server: setup starts four consoles, six sleep. Console 2 has rung the bell. */
export const STAGE_CONSOLES: Console[] = [
  { n: 1, program: 'apt', state: 'here', about: 'a system upgrade' },
  { n: 2, program: 'codex', state: 'needs-you', about: AGENT_ANSWERED },
  { n: 3, program: 'bash', state: 'idle', about: 'a short git log, and a shell that waits' },
  { n: 4, program: 'vite', state: 'running', about: 'a dev server' },
  ...[5, 6, 7, 8, 9, 10].map((n) => ({ n, ...SLEEPER })),
]

/** Packages done at a moment on the server's clock, read from the recorded screen of console 1. */
export function packagesDone(recording: Recording, second: number) {
  const rows = frameAt(recording.screens['1']!, second).map((row) => recording.lines[row])
  const meter = new RegExp(`(\\d+) of ${PACKAGES}`).exec(rows.join('\n'))
  return meter ? Number(meter[1]) : 0
}
