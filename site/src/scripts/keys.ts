/** The key caps of "Use": each shows what its console does, as the bar does. */
import { SHELL, STATE_NAMES } from '../lib/screens'
import type { Consoles } from './consoles'

const TOOLS = new Set([11, 12])

function paintKey(key: HTMLElement, consoles: Consoles) {
  const n = Number(key.dataset.key)
  const pressed = !consoles.offline && n === consoles.shown
  key.setAttribute('aria-pressed', String(pressed))
  key.setAttribute('aria-disabled', String(consoles.offline))
  if (TOOLS.has(n)) {
    if (pressed) key.dataset.state = 'here'
    else delete key.dataset.state
    return
  }
  const state = consoles.state(n)
  key.dataset.state = state === 'here' && !pressed ? 'running' : state
  const what = key.querySelector('[data-what]')
  if (what) what.textContent = state === 'here' ? consoles.program(n) || SHELL : state === 'running' ? consoles.program(n) : STATE_NAMES[state]
}

export function paintKeys(root: HTMLElement, consoles: Consoles) {
  for (const key of root.querySelectorAll<HTMLElement>('[data-key]')) paintKey(key, consoles)
}
