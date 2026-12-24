/**
 * Cuts recorded lines by terminal columns. A line is HTML from capture/ansi.py:
 * text, entities, and one level of `<i class="…">` for colours.
 */
const PIECES = /<i [^>]*>|<\/i>|&\w+;|[^<&]/gsu
const PLAIN = ''

interface Cell {
  /** One character, escaped as in the line. */
  text: string
  /** The opening tag of its colour, or nothing. */
  tag: string
}

function cellsOf(line: string) {
  const cells: Cell[] = []
  let tag = PLAIN
  for (const [piece] of line.matchAll(PIECES)) {
    if (piece.startsWith('</')) tag = PLAIN
    else if (piece.startsWith('<')) tag = piece
    else cells.push({ text: piece, tag })
  }
  return cells
}

/** Columns `from` up to `to`, with spaces where the line is shorter; without `to`, the rest of the line as it is. */
export function cut(line: string, from: number, to?: number) {
  const cells = cellsOf(line).slice(from, to)
  while (to !== undefined && cells.length < to - from) cells.push({ text: ' ', tag: PLAIN })
  let html = ''
  let open = PLAIN
  for (const { text, tag } of cells) {
    if (tag !== open) html += (open && '</i>') + tag
    open = tag
    html += text
  }
  return html + (open && '</i>')
}

/** The columns at which `mark` stands. */
export const columnsOf = (line: string, mark: string) => cellsOf(line).flatMap(({ text }, column) => (text === mark ? [column] : []))

/** `popup` over `below`, between two columns. */
export const overlay = (below: string, popup: string, from: number, to: number) => cut(below, 0, from) + cut(popup, from, to) + cut(below, to)
