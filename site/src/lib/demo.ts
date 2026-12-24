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
/** From this width the terminal and the server stand side by side with the wide recording. Below it the narrow one is easier to read. */
export const STAGE_WIDE_QUERY = '(min-width: 80rem)'

/**
 * One thing that happens, so many milliseconds into its step. `type`, `recall`
 * and `enter` are the laptop's command line; `cut` breaks the connection and
 * `drop` is the moment the laptop notices; a key is pressed, held or released;
 * a console is opened, or the question in it gets its answer; `say` shows the
 * next part of the step.
 */
export type Beat =
  | [at: number, verb: 'type' | 'recall' | 'enter' | 'connect' | 'cut' | 'drop']
  | [at: number, verb: 'press' | 'hold' | 'release', key: string]
  | [at: number, verb: 'open' | 'answer' | 'say', what: number]

/** One sentence of a step, and what the hands do while it stands there: a command, keys or an icon. */
export interface Part {
  say: string
  /** A command typed on the laptop. */
  command?: string
  keys?: string[]
  icon?: IconName
}

export interface Step {
  name: string
  /** In the order a `say` beat shows them. The first one opens the step. */
  parts: Part[]
  /** How long the step stays in the automatic run: as long as its content needs. */
  ms: number
  beats: Beat[]
  /** What the step leaves behind: a connection, none, or these consoles opened in turn. */
  end: 'connect' | 'cut' | number[]
}

/** When the film presses Enter in its first step: after the last key of the command. */
const ENTER_AT = 2500
/** When it presses the F-key of a step, a moment after Ctrl goes down. */
const AMBER_AT = 2400
const YES_AT = 5200
/** Then it walks along the consoles, one key after another, so that nobody misses what a key does. */
const WALK = [1, 2, 3, 4]
const WALK_AT = 8600
const WALK_MS = 950
const WAKE_AT = 3000
const BACK_AT = 8200

/** NOTE(intent): one story of about forty seconds. It leaves a running upgrade, loses the line, and rests on that same upgrade. */
export const STEPS: Step[] = [
  {
    name: 'Connect',
    parts: [
      { say: 'Type one command on your computer.', command: CONNECT, keys: ['Enter'] },
      { say: 'Connected. pTTY opens console 1, where a system upgrade runs.' },
    ],
    ms: 7600,
    beats: [[900, 'type'], [ENTER_AT, 'press', 'Enter'], [ENTER_AT, 'enter'], [ENTER_AT + DIAL_MS, 'connect'], [ENTER_AT + DIAL_MS, 'say', 1]],
    end: 'connect',
  },
  {
    name: 'SSH drops',
    parts: [{ say: 'The Wi-Fi is gone. Nothing is lost: on the server the upgrade goes on.', icon: 'cut' }],
    ms: 6600,
    // The line goes as the sentence says so; the laptop notices two seconds later.
    beats: [[300, 'cut'], [2300, 'drop']],
    end: 'cut',
  },
  {
    name: 'Come back',
    parts: [
      { say: 'Arrow up brings the command back, Enter runs it.', keys: ['↑', 'Enter'] },
      { say: 'Connected again. Console 1, and the upgrade never stopped.' },
    ],
    ms: 7400,
    beats: [[1000, 'press', '↑'], [1000, 'recall'], [2200, 'press', 'Enter'], [2200, 'enter'], [2200 + DIAL_MS, 'connect'], [2200 + DIAL_MS, 'say', 1]],
    end: 'connect',
  },
  {
    name: 'Switch',
    parts: [
      { say: 'Amber means: an agent waits for you. Go to its console.', keys: ['Ctrl', 'F2'] },
      { say: 'The agent asks. You press Enter for yes, and it works on.', keys: ['Enter'] },
      { say: 'One key, one console. Hold Ctrl and walk through them.', keys: ['Ctrl', ...WALK.map((n) => `F${n}`)] },
    ],
    ms: 13400,
    beats: [
      [AMBER_AT - 600, 'hold', 'Ctrl'], [AMBER_AT, 'press', 'F2'], [AMBER_AT, 'open', 2], [AMBER_AT + 700, 'release', 'Ctrl'], [AMBER_AT + 700, 'say', 1],
      [YES_AT, 'hold', 'Enter'], [YES_AT, 'answer', 2], [YES_AT + 500, 'release', 'Enter'],
      [WALK_AT - 1700, 'say', 2], [WALK_AT - 600, 'hold', 'Ctrl'],
      ...WALK.flatMap((n, i): Beat[] => [[WALK_AT + i * WALK_MS, 'press', `F${n}`], [WALK_AT + i * WALK_MS, 'open', n]]),
      [WALK_AT + WALK.length * WALK_MS, 'release', 'Ctrl'],
    ],
    end: [2, 4],
  },
  {
    name: 'Wake',
    parts: [
      { say: 'A dark tab is a sleeping console. It starts when you go to it.', keys: ['Ctrl', 'F5'] },
      { say: 'And back to console 1. The upgrade still runs.', keys: ['Ctrl', 'F1'] },
    ],
    ms: 10400,
    beats: [
      [WAKE_AT - 600, 'hold', 'Ctrl'], [WAKE_AT, 'press', 'F5'], [WAKE_AT, 'open', 5], [WAKE_AT + 700, 'release', 'Ctrl'],
      [BACK_AT - 1700, 'say', 1], [BACK_AT - 600, 'hold', 'Ctrl'], [BACK_AT, 'press', 'F1'], [BACK_AT, 'open', 1], [BACK_AT + 700, 'release', 'Ctrl'],
    ],
    end: [5, 1],
  },
]

const SLEEPER: Omit<Console, 'n'> = { program: '', state: 'asleep', about: 'a clean shell' }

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
