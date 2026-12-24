/**
 * The SSH line between your computer and the server: its four states, in the one
 * word each that every page and every test uses, and how long the film takes to
 * type the command and to connect.
 */
export const LINE = {
  none: 'Not connected',
  dial: 'Connecting',
  on: 'Connected',
  lost: 'Connection lost',
} as const

export type Line = keyof typeof LINE

/** One key of the typed command. */
export const TYPE_MS = 75
/** How long the laptop waits for the connection: long enough to read the word. */
export const DIAL_MS = 1600
/** How long a sleeping console takes to show its prompt: long enough to read "waking up". */
export const WAKE_MS = 1500
