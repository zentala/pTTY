/** Which key presses belong to the player, and which stay with the browser. */

/**
 * NOTE(intent): the real chords work here too, except those a browser needs.
 * Ctrl+F4 closes the tab, Ctrl+F5 reloads, F11 and F12 are full screen and
 * developer tools. Plain F-keys are never touched. Digits reach all ten.
 */
const SAFE_CHORDS = new Set([1, 2, 3, 6, 7, 8, 9, 10])
const TAKES_TEXT = 'input:not([type=checkbox]), textarea, select'

/** At least half of the element is on the screen. */
export function inView(element: Element) {
  const { top, bottom } = element.getBoundingClientRect()
  const middle = (top + bottom) / 2
  return middle > 0 && middle < window.innerHeight
}

export function isTyping(event: KeyboardEvent) {
  const target = event.composedPath()[0]
  return target instanceof HTMLElement && (target.isContentEditable || target.matches(TAKES_TEXT))
}

/** The console a key press asks for, or null. */
export function consoleOf(event: KeyboardEvent, digits: boolean) {
  if (event.altKey || event.metaKey || event.shiftKey) return null
  if (event.ctrlKey) {
    const n = Number(/^F(\d+)$/.exec(event.key)?.[1])
    return SAFE_CHORDS.has(n) ? n : null
  }
  if (!digits || !/^\d$/.test(event.key)) return null
  return event.key === '0' ? 10 : Number(event.key)
}
