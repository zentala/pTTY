/**
 * The recorded screens (see capture/) and what runs in each console.
 * A frame is [seconds, line numbers]; a line is ready-made HTML from capture/ansi.py.
 * A frame of the laptop's own command line also has the place of its cursor.
 */
export type Frame = [at: number, rows: number[], cursor?: [column: number, row: number]]

export interface Recording {
  cols: number
  rows: number
  lines: string[]
  /** The rows of the manager: under the cursor, and of a console that was opened and left. */
  list: { top: number; here: number[]; seen: number[] }
  screens: Record<string, Frame[]>
}

export type State = 'here' | 'needs-you' | 'running' | 'idle' | 'asleep'

/** One console as a page opens it: its program, its tab, and what to say about it. */
export interface Console {
  n: number
  program: string
  state: State
  about: string
}

/** The agent of console 2: its question stands until somebody opens the console. Two seconds later the recording answers yes. */
export const AGENT_ABOUT = 'an agent asks before it migrates the database. The recording answers yes, and it goes on'

/** "Use": what the bar and the keys show before the visitor touches anything. */
export const CONSOLES: Console[] = [
  { n: 1, program: 'apt', state: 'here', about: 'a system upgrade' },
  { n: 2, program: 'codex', state: 'needs-you', about: AGENT_ABOUT },
  { n: 3, program: 'bash', state: 'idle', about: 'the git log of pTTY itself' },
  { n: 4, program: 'vite', state: 'running', about: 'a dev server' },
  { n: 5, program: 'bash', state: 'idle', about: 'ptty list, for scripts and agents' },
  { n: 6, program: 'bash', state: 'idle', about: 'a clean shell' },
  { n: 7, program: 'bash', state: 'idle', about: 'a test run that has finished' },
  { n: 8, program: 'less', state: 'running', about: 'less, reading one of the scripts pTTY is made of' },
  { n: 9, program: '', state: 'asleep', about: 'it was asleep, and your key started it' },
  { n: 10, program: '', state: 'asleep', about: 'it was asleep, and your key started it' },
]

/** From this window width a page shows the wide recording. */
export const WIDE_QUERY = '(min-width: 60rem)'
export const WIDE_COLS = 120
export const NARROW_COLS = 48

/** The page opens on a job that already runs, so the first screen is not empty. */
export const OPENING_SECOND = 22

export const STATE_NAMES: Record<State, string> = {
  here: 'here',
  'needs-you': 'needs you',
  running: 'running',
  idle: 'idle',
  asleep: 'asleep',
}

/** The last frame at or before a moment. */
export function frameAt(frames: Frame[], second: number): number[] {
  let rows = frames[0]![1]
  for (const [at, next] of frames) {
    if (at > second) break
    rows = next
  }
  return rows
}
