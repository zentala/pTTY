/**
 * The recorded screens (see capture/) and what runs in each console.
 * A frame is [seconds, line numbers]; a line is ready-made HTML from capture/ansi.py.
 */
export type Frame = [at: number, rows: number[]]

export interface Recording {
  cols: number
  rows: number
  lines: string[]
  /** The rows of the manager: under the cursor, and of a console that was opened and left. */
  list: { top: number; here: number[]; seen: number[] }
  screens: Record<string, Frame[]>
}

export type State = 'here' | 'needs-you' | 'running' | 'idle' | 'asleep'

/** What the bar and the keys show before the visitor touches anything. */
export const CONSOLES: { n: number; program: string; state: State; about: string }[] = [
  { n: 1, program: 'claude', state: 'here', about: 'an agent moves 60 files' },
  { n: 2, program: 'codex', state: 'needs-you', about: 'an agent asks before it migrates the database' },
  { n: 3, program: 'bash', state: 'idle', about: 'the git log of pTTY itself' },
  { n: 4, program: 'vite', state: 'running', about: 'a dev server' },
  { n: 5, program: 'bash', state: 'idle', about: 'ptty list, for scripts and agents' },
  { n: 6, program: 'bash', state: 'idle', about: 'exit asks before it ends anything' },
  { n: 7, program: 'bash', state: 'idle', about: 'a test run that has finished' },
  { n: 8, program: 'less', state: 'running', about: 'less, reading one of the scripts pTTY is made of' },
  { n: 9, program: '', state: 'asleep', about: 'it was asleep, its key started a clean shell' },
  { n: 10, program: '', state: 'asleep', about: 'it was asleep, its key started a clean shell' },
]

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
