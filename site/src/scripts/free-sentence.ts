/** The sentence for what the visitor does on their own in the demo, and the keys that they can press then. */
const ENTER = { connect: 'Enter: run the command', answer: 'Enter: answer yes' }
/** What Enter does: run the command on a laptop without a connection, or answer the agent. */
export type Offer = keyof typeof ENTER

export function freeSentence(root: HTMLElement, text: string, offer?: Offer) {
  const keys = root.querySelector<HTMLElement>('[data-own-keys]')!
  root.querySelector('[data-free]')!.textContent = text
  keys.hidden = !offer
  keys.dataset.offer = offer
  if (offer) keys.querySelector("[data-own='enter']")!.setAttribute('aria-label', ENTER[offer])
}
