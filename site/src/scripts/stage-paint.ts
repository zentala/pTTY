/**
 * What the demo draws around its terminal: the state of the line in a word, the
 * wire, the server box with the life of its consoles, and the function keys
 * beside the steps.
 */
import { ASLEEP, PACKAGES, packagesDone, STAGE_CONSOLES, WAKING } from '../lib/demo'
import { LINE, type Line } from '../lib/line'
import { SHELL, type Recording } from '../lib/screens'
import type { Clock } from './clock'
import type { Consoles } from './consoles'

const SHOWN_ON_KEYS = new Set(['here', 'needs-you', 'asleep'])
const CALM = window.matchMedia('(prefers-reduced-motion: reduce)')
const BLIP: Keyframe[] = [{ opacity: 1, scale: 1 }, { opacity: 0.4, scale: 0.7 }]
const BLIP_MS = 900

/** One console in the server box, in the colour of its tab; without a connection nobody is in any of them. */
function paintSlot(slot: HTMLElement, n: number, consoles: Consoles) {
  const state = consoles.waking === n ? 'waking' : consoles.frozen ? consoles.onServer(n) : consoles.state(n)
  slot.dataset.state = state
  slot.querySelector('[data-name]')!.textContent = state === 'asleep' ? ASLEEP : state === 'waking' ? WAKING : STAGE_CONSOLES[n - 1]!.program || SHELL
  const beat = String(consoles.beat(n))
  if (slot.dataset.beat === beat) return
  slot.dataset.beat = beat
  slot.toggleAttribute('data-works', beat !== '-1')
  if (beat !== '-1' && !CALM.matches) slot.querySelector('.blip')?.animate(BLIP, { duration: BLIP_MS, easing: 'ease-out' })
}

export function paintStage(root: HTMLElement, consoles: Consoles, clock: Clock, recording: Recording | undefined, dialing: boolean) {
  const line: Line = dialing ? 'dial' : consoles.line
  root.dataset.line = line
  root.querySelector('[data-line-word]')!.textContent = LINE[line]
  root.classList.toggle('frozen', consoles.frozen)
  root.classList.toggle('asking', consoles.asking)
  root.classList.toggle('lost', !dialing && (consoles.frozen || (consoles.offline && consoles.away !== 'typing')))
  root.querySelectorAll<HTMLElement>('[data-slot]').forEach((slot, i) => paintSlot(slot, i + 1, consoles))
  for (const key of root.querySelectorAll<HTMLElement>('.steps .key')) {
    const state = /^F\d+$/.test(key.textContent!) ? consoles.state(Number(key.textContent!.slice(1))) : ''
    if (SHOWN_ON_KEYS.has(state)) key.dataset.state = state
    else delete key.dataset.state
  }
  if (!recording) return
  const done = packagesDone(recording, clock.now())
  root.querySelector<HTMLElement>('[data-meter]')!.style.width = `${(done / PACKAGES) * 100}%`
  root.querySelector('[data-count]')!.textContent = String(done)
}
