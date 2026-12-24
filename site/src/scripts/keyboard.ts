/** Which key presses belong to the player, and which stay with the browser. */

/**
 * NOTE(intent): the real chords work here too, except those a browser needs.
 * Ctrl+F4 closes the tab and Ctrl+F5 reloads. Plain F-keys are never touched:
 * F11 and F12 alone are full screen and developer tools. Digits reach all ten.
 */
const SAFE_CHORDS = new Set([1, 2, 3, 6, 7, 8, 9, 10, 11, 12])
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

/** The console a key press asks for, or null. Digits come first: they are safe in every browser. */
export function consoleOf(event: KeyboardEvent) {
  if (event.altKey || event.metaKey || event.shiftKey) return null
  if (event.ctrlKey) {
    const n = Number(/^F(\d+)$/.exec(event.key)?.[1])
    return SAFE_CHORDS.has(n) ? n : null
  }
  if (!/^\d$/.test(event.key)) return null
  return event.key === '0' ? 10 : Number(event.key)
}

/**
 * Whether a key press answers the question in console `open`: y, or Enter that
 * no other control wants. On the key or the tab of that console, Enter is a key in it.
 */
export function isAnswer(event: KeyboardEvent, open: number) {
  if (event.altKey || event.ctrlKey || event.metaKey || event.shiftKey) return false
  if (event.key === 'y') return true
  if (event.key !== 'Enter') return false
  const target = event.target as Element
  const cap = target.closest<HTMLElement>('[data-key], [data-tab]')
  return cap ? Number(cap.dataset.key ?? cap.dataset.tab) === open : target.closest('a, button, summary') === null
}
