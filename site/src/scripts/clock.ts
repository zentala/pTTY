/**
 * Time on the recorded server. It follows the wall clock, so a visitor who looks
 * at another console, cuts the line or leaves the tab finds that work went on.
 */
export class Clock {
  private elapsed: number
  private since: number | null = null

  constructor(start: number) {
    this.elapsed = start
  }

  get running() {
    return this.since !== null
  }

  now() {
    return this.elapsed + (this.since === null ? 0 : (Date.now() - this.since) / 1000)
  }

  play() {
    this.since ??= Date.now()
  }

  pause() {
    this.elapsed = this.now()
    this.since = null
  }

  /** Time passes at once: for a visitor who asked for no motion and clicks through. */
  skip(seconds: number) {
    this.elapsed += seconds
  }
}
