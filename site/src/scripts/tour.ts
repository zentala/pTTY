/** The opening tour: it presses the keys once, then hands over. */
export type TourStep = { after: number; caption: string } & ({ key: number } | { cut: true } | { connect: true } | { end: true })

export const TOUR: TourStep[] = [
  { after: 2.2, key: 11, caption: 'Ctrl+F11 lists all ten. Console 2 is amber: it needs an answer.' },
  { after: 3.2, key: 2, caption: 'Ctrl+F2 opens it. Nothing else to press.' },
  { after: 2.8, key: 1, caption: 'Ctrl+F1, and you are back. The agent went on without you.' },
  { after: 3, cut: true, caption: 'The connection drops.' },
  { after: 2.8, connect: true, caption: 'Connect again: same console, more files done.' },
  { after: 4, end: true, caption: 'Your turn. Press a digit or click a key.' },
]

export class Tour {
  private index = 0
  private timer: number | undefined

  constructor(private readonly act: (step: TourStep) => void) {}

  get over() {
    return this.index >= TOUR.length
  }

  play() {
    const step = TOUR[this.index]
    if (!step || this.timer) return
    this.timer = window.setTimeout(() => {
      this.timer = undefined
      this.index += 1
      this.act(step)
      this.play()
    }, step.after * 1000)
  }

  pause() {
    window.clearTimeout(this.timer)
    this.timer = undefined
  }

  /** The visitor took over. */
  stop() {
    this.pause()
    this.index = TOUR.length
  }
}
