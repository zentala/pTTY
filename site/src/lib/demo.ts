/**
 * The guided demo of the first page: five steps, told as a small film in which
 * nothing happens without a cause. Every screen is recorded from the real program
 * (src/data/stage-*.json, made by capture/capture.py): a new server with four
 * consoles awake and six asleep.
 */
import type { IconName } from './icons'
import { CONNECT } from './links'
import { AGENT_ABOUT, frameAt, type Console, type Recording } from './screens'

export const PACKAGES = 480
/** The page opens on an upgrade that already runs. */
export const OPENING_SECOND = 30
/** What the server box calls a console with only a shell, and one that has not started. */
export const SHELL = 'bash'
export const ASLEEP = 'asleep'

/**
 * One thing that happens, so many milliseconds into its step. `type`, `recall`
 * and `enter` are the laptop's command line; `cut` breaks the connection and
 * `drop` is the moment the laptop notices; a key is pressed, held or released;
 * a console is opened, or the question in it gets its answer.
 */
export type Beat =
  | [at: number, verb: 'type' | 'recall' | 'enter' | 'connect' | 'cut' | 'drop']
  | [at: number, verb: 'press' | 'hold' | 'release', key: string]
  | [at: number, verb: 'open' | 'answer', console: number]

export interface Step {
  name: string
  say: string
  /** A command typed on the laptop, keys, or an icon. */
  command?: string
  keys?: string[]
  icon?: IconName
  /** How long the step stays in the automatic run: as long as its content needs. */
  ms: number
  beats: Beat[]
  /** What the step leaves behind: a connection, none, or these consoles opened in turn. */
  end: 'connect' | 'cut' | number[]
}

export const STEPS: Step[] = [
  {
    name: 'Connect',
    command: CONNECT,
    keys: ['Enter'],
    say: 'Type one command on your computer. pTTY opens console 1, where a system upgrade runs.',
    ms: 7000,
    beats: [[900, 'type'], [2500, 'press', 'Enter'], [2500, 'enter'], [3700, 'connect']],
    end: 'connect',
  },
  {
    name: 'SSH drops',
    icon: 'cut',
    say: 'The Wi-Fi is gone. Nothing is lost: on the server the upgrade goes on.',
    ms: 6400,
    beats: [[1100, 'cut'], [3000, 'drop']],
    end: 'cut',
  },
  {
    name: 'Come back',
    command: CONNECT,
    keys: ['↑', 'Enter'],
    say: 'Arrow up brings the command back. Console 1 again, and the upgrade never stopped.',
    ms: 6800,
    beats: [[1000, 'press', '↑'], [1000, 'recall'], [2200, 'press', 'Enter'], [2200, 'enter'], [3400, 'connect']],
    end: 'connect',
  },
  {
    name: 'Switch',
    keys: ['Ctrl', 'F2', 'Enter', 'F3', 'F4'],
    say: 'Hold Ctrl and press a function key: every console has its own. Amber means it waits for you: answer, and it goes on.',
    // NOTE(intent): the recorded agent answers by itself two seconds after its console opens; Enter comes just before.
    ms: 13200,
    beats: [
      [900, 'hold', 'Ctrl'], [1500, 'press', 'F2'], [1500, 'open', 2], [2300, 'release', 'Ctrl'],
      [3400, 'press', 'Enter'], [3400, 'answer', 2],
      [7400, 'hold', 'Ctrl'], [8000, 'press', 'F3'], [8000, 'open', 3], [10300, 'press', 'F4'], [10300, 'open', 4], [11700, 'release', 'Ctrl'],
    ],
    end: [2, 3, 4],
  },
  {
    name: 'Wake',
    keys: ['Ctrl', 'F5'],
    say: 'A dark tab is a sleeping console. It starts when you go to it.',
    ms: 5600,
    beats: [[900, 'hold', 'Ctrl'], [1500, 'press', 'F5'], [1500, 'open', 5], [2600, 'release', 'Ctrl']],
    end: [5],
  },
]

const SLEEPER: Omit<Console, 'n'> = { program: '', state: 'asleep', about: 'it was asleep, and you started it' }

/** A new server: setup starts four consoles, six sleep. Console 2 has rung the bell. */
export const STAGE_CONSOLES: Console[] = [
  { n: 1, program: 'apt', state: 'here', about: 'a system upgrade' },
  { n: 2, program: 'codex', state: 'needs-you', about: AGENT_ABOUT },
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
