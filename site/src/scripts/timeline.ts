/** Things that happen after so many milliseconds, and that can stand still in between. */
interface Entry {
  act: () => void
  left: number
  since: number
  timer?: number
}

export class Timeline {
  private entries = new Set<Entry>()

  at(ms: number, act: () => void) {
    const entry: Entry = { act, left: ms, since: 0 }
    this.entries.add(entry)
    this.arm(entry)
  }

  private arm(entry: Entry) {
    entry.since = Date.now()
    entry.timer = window.setTimeout(() => {
      this.entries.delete(entry)
      entry.act()
    }, entry.left)
  }

  pause() {
    for (const entry of this.entries) {
      window.clearTimeout(entry.timer)
      entry.left -= Date.now() - entry.since
    }
  }

  resume() {
    for (const entry of this.entries) this.arm(entry)
  }

  clear() {
    for (const entry of this.entries) window.clearTimeout(entry.timer)
    this.entries.clear()
  }
}
