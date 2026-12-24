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

/** The agent of console 2 asks. Its question stands until the visitor answers it: nobody answers for them. */
export const AGENT_ASKS = 'an agent asks before it migrates the database. Enter, or a click on its first answer, says yes'
export const AGENT_ANSWERED = 'the agent has its yes and works on'
/** The line of the recorded question that is its first answer. */
export const AGENT_YES = 'Yes, proceed'

/** "Use": what the bar and the keys show before the visitor touches anything. */
export const CONSOLES: Console[] = [
  { n: 1, program: 'apt', state: 'here', about: 'a system upgrade' },
  { n: 2, program: 'codex', state: 'needs-you', about: AGENT_ANSWERED },
  { n: 3, program: 'bash', state: 'idle', about: 'the git log of pTTY itself' },
  { n: 4, program: 'vite', state: 'running', about: 'a dev server' },
  { n: 5, program: 'bash', state: 'idle', about: 'ptty list, for scripts and agents' },
  { n: 6, program: 'bash', state: 'idle', about: 'a clean shell' },
  { n: 7, program: 'bash', state: 'idle', about: 'a test run that has finished' },
  { n: 8, program: 'less', state: 'running', about: 'less, reading one of the scripts pTTY is made of' },
  { n: 9, program: '', state: 'asleep', about: 'it was asleep, and your key started it' },
  { n: 10, program: '', state: 'asleep', about: 'it was asleep, and your key started it' },
]

/** What a console with only a shell is called. */
export const SHELL = 'bash'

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

/** The number of the last frame at or before a moment; before the film starts, its first frame. */
export function frameIndexAt(frames: Frame[], second: number) {
  let index = 0
  frames.forEach(([at], i) => {
    if (at <= second) index = i
  })
  return index
}

/** The rows of that frame. */
export const frameAt = (frames: Frame[], second: number): number[] => frames[frameIndexAt(frames, second)]![1]
