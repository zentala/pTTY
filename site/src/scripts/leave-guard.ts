/**
 * NOTE(intent): a visitor who has used Ctrl with an F-key on this page may press
 * Ctrl+F4 next, and a browser closes the tab on that. So while Ctrl is held after
 * such a key, the browser asks before it leaves. At no other time: a link, a
 * reload, or a tab closed with the mouse leave at once.
 */
const F_KEY = /^F\d+$/
let used = false
let armed = false

const ask = (event: BeforeUnloadEvent) => event.preventDefault()

function arm(now: boolean) {
  if (now === armed) return
  armed = now
  if (now) window.addEventListener('beforeunload', ask)
  else window.removeEventListener('beforeunload', ask)
}

/** The visitor opened a console with Ctrl and an F-key: from now on Ctrl is watched. */
export function chordUsed() {
  used = true
  arm(true)
}

// Ctrl with any other key, such as R for a reload, is the visitor's own wish to leave.
document.addEventListener('keydown', (event) => arm(used && event.ctrlKey && (event.key === 'Control' || F_KEY.test(event.key))))
document.addEventListener('keyup', (event) => {
  if (!event.ctrlKey) arm(false)
})
window.addEventListener('blur', () => arm(false))
