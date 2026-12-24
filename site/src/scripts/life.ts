/**
 * The row under the window of "Use": a word for what the screen on show does,
 * the server's clock, and what the visitor can do next. A still screen never
 * says "Playing": it says that nothing moves there and offers the consoles that are busy.
 */
import { LINE, type Line } from '../lib/line'
import { SHELL } from '../lib/screens'
import type { Clock } from './clock'
import type { Consoles } from './consoles'

const WORDS = {
  playing: 'Playing',
  paused: 'Paused',
  over: 'The recording is over',
  lost: LINE.lost,
  'lost-paused': `${LINE.lost}, paused`,
  dial: LINE.dial,
  on: LINE.on,
  asks: 'The agent waits for your answer',
  quiet: 'Nothing runs in this console',
  still: 'Nothing moves on this screen',
}
export type Life = keyof typeof WORDS

/** What stands under the state: the line of the recording, the busy consoles, or the key that answers. */
const OFFERS: Partial<Record<Life, 'busy' | 'answer'>> = { quiet: 'busy', still: 'busy', asks: 'answer' }
const LAST_CONSOLE = 10

const minutes = (seconds: number) => `${Math.floor(seconds / 60)}:${String(Math.floor(seconds % 60)).padStart(2, '0')}`

/** `line` is the state of the SSH line; `fresh` says that the connection has only just come back. */
export function lifeOf(consoles: Consoles, clock: Clock, line: Line, fresh: boolean, over: boolean): Life {
  if (over) return 'over'
  if (line === 'dial') return 'dial'
  if (line !== 'on') return clock.running ? 'lost' : 'lost-paused'
  if (fresh) return 'on'
  // A question waits for the visitor whether the clock runs or not.
  if (consoles.asking) return 'asks'
  if (!clock.running) return 'paused'
  const shown = consoles.shown
  if (consoles.beat(shown) !== -1) return 'playing'
  return shown <= LAST_CONSOLE && [SHELL, ''].includes(consoles.program(shown)) ? 'quiet' : 'still'
}

/** A console is busy when its screen changes at this moment, or when it waits for the visitor. */
const busy = (consoles: Consoles, n: number) => n !== consoles.shown && (consoles.onServer(n) === 'needs-you' || consoles.beat(n) !== -1)

export function paintLife(row: HTMLElement, consoles: Consoles, clock: Clock, life: Life, end: number) {
  const find = (selector: string) => row.querySelector<HTMLElement>(selector)!
  const now = Math.min(clock.now(), end)
  row.dataset.state = life
  row.toggleAttribute('data-running', clock.running && life !== 'over')
  find('[data-life-state]').textContent = WORDS[life]
  find('[data-life-clock]').textContent = minutes(now)
  find('[data-life-length]').textContent = minutes(end)
  find('[data-life-bar]').style.width = end ? `${(now / end) * 100}%` : '0'
  let offered = 0
  for (const go of row.querySelectorAll<HTMLElement>('[data-go]')) {
    const n = Number(go.dataset.go)
    go.hidden = !busy(consoles, n)
    if (go.hidden) continue
    offered++
    const state = consoles.onServer(n)
    if (state === 'needs-you') go.querySelector<HTMLElement>('.key')!.dataset.state = state
    else delete go.querySelector<HTMLElement>('.key')!.dataset.state
  }
  const offer = OFFERS[life] ?? 'track'
  row.dataset.offer = offer === 'busy' && !offered ? 'track' : offer
}
