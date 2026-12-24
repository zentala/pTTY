/** What the visitor has in their hands: words for a mouse and a keyboard, or for a finger. */
const TOUCH = window.matchMedia('(pointer: coarse)').matches

export const CLICK = TOUCH ? 'Tap' : 'Click'
/** The agent of console 2 asks. Its question stands until the visitor answers it: nobody answers for them. */
export const AGENT_ASKS = TOUCH ? 'an agent asks. Tap Enter, or its first answer' : 'an agent asks. Press Enter, or click its first answer'
export const CLOSES = TOUCH ? 'Tap a tab to close it.' : 'Escape closes it.'
