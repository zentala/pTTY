/**
 * The manager and the help as they stand over a console. Both are recorded over
 * console 1; here they are laid, column by column, over the console that is open.
 */
import { columnsOf, cut, overlay } from '../lib/cells'
import type { Recording } from '../lib/screens'

export const MANAGER = 11
export const HELP = 12
export const POPUPS = new Set([MANAGER, HELP])
const [LEFT_TOP, RIGHT_TOP, LEFT_END, WALL] = ['╭', '╮', '╰', '│']

/** A console in the list: its row as the program opens, or as it is after a visit. */
type RowOf = (n: number) => 'first' | 'seen'

/** The list as it opens from console `current`, with the preview of that console; every other row says what its tab says. */
function manager({ lines, list, screens }: Recording, current: number, rowOf: RowOf) {
  const rows = list.views[current - 1]!.map((row) => lines[row]!)
  const first = screens[MANAGER]![0]![1]
  const [wall, end] = columnsOf(rows[list.top]!, WALL) as [number, number]
  list.seen.forEach((seen, i) => {
    if (i + 1 === current) return
    const at = list.top + i
    const row = lines[rowOf(i + 1) === 'seen' ? seen : first[at]!]!
    rows[at] = overlay(rows[at]!, row, wall, end)
  })
  return rows
}

/** `below` with the popup over it. The bar, the last row, stays free. */
export function withPopup(popup: number, recording: Recording, below: string[], current: number, rowOf: RowOf) {
  const { lines, screens } = recording
  const rows = popup === MANAGER ? manager(recording, current, rowOf) : screens[popup]![0]![1].map((row) => lines[row]!)
  const from = columnsOf(rows[0]!, LEFT_TOP)[0]!
  const to = columnsOf(rows[0]!, RIGHT_TOP)[0]! + 1
  const last = rows.findIndex((row) => cut(row, from, from + 1).includes(LEFT_END))
  return below.map((line, i) => (i <= last ? overlay(line, rows[i]!, from, to) : line))
}
