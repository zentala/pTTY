/**
 * The guided demo of the first page: five steps, one idea each. Every screen on
 * its stage is recorded from the real program (src/data/stage.json, made by
 * capture/capture.py): a new server with four consoles awake and six asleep.
 */
import type { IconName } from './icons'
import { frameAt, type Recording, type State } from './screens'

/** Rows of the recorded screen above the status bar. */
export const STAGE_ROWS = 7
export const PACKAGES = 480
/** The page opens on an upgrade that already runs. */
export const OPENING_SECOND = 30

export type Scene = 'laptop' | 'upgrade' | 'question' | 'waking' | 'fresh' | 'lost'

/**
 * The recorded screen of each scene. A console that wakes has none: its screen
 * is empty for a moment, then it is the recorded screen of `fresh`.
 */
const SCREEN: Record<Exclude<Scene, 'waking'>, string> = { laptop: 'laptop', upgrade: '1', question: '2', fresh: '5', lost: 'drop' }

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
  { name: 'Come back', command: 'ssh -t server ptty 1', say: 'Console 1 again. The upgrade never stopped.', open: 1, scene: 'upgrade' },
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

/** The rows of a scene as HTML, at a moment on the server's clock. */
export function sceneRows(recording: Recording, scene: Scene, second: number): string[] {
  if (scene === 'waking') return Array<string>(STAGE_ROWS).fill('')
  const frames = recording.screens[SCREEN[scene]]!
  const rows = scene === 'upgrade' ? frameAt(frames, second) : frames.at(-1)![1]
  return rows.slice(0, STAGE_ROWS).map((line) => recording.lines[line]!)
}

/** Packages done, read from the meter on the recorded screen of console 1. */
export function packagesDone(recording: Recording, second: number) {
  const meter = new RegExp(`(\\d+) of ${PACKAGES}`).exec(sceneRows(recording, 'upgrade', second).join('\n'))
  return meter ? Number(meter[1]) : 0
}
