/**
 * The words of pTTY's status bar, as src/status-format-v4.tmux writes them at each
 * width. The page draws the bar from state so that tabs can change; a test holds
 * its text against the bar in the recordings.
 */
import type { Recording, State } from './screens'

/** From this width the bar has the logo and "F" before a number. */
export const WIDE_FROM = 70
/** From this width, with icons on, every console tab carries an icon. */
export const TAB_ICONS_FROM = 93
/** From this width it shows user@host: the icons in the tabs take ten columns. */
export const hostFrom = (icons: boolean) => (icons ? 120 : 110)
export const MENU = 11
export const HELP = 12

const ICONS = { logo: '󰢩', tab: '󰢩', menu: '󱫋', help: '󰲊' }
const PLAIN = { logo: '>_', tab: '', menu: '≡', help: '?' }

export interface BarLook {
  cols: number
  /** `ptty set icons on`: Nerd Font icons. Off: plain characters. */
  icons: boolean
  /** Every console tab carries an icon too. */
  tabIcons: boolean
}

export type TabState = State | 'tool' | 'under' | 'waking'

/** The text of one tab, with the space on both sides that pTTY gives it. */
export function tabText(n: number, { cols, icons, tabIcons }: BarLook) {
  const set = icons ? ICONS : PLAIN
  if (cols < WIDE_FROM) return n === MENU ? ' ≡ ' : n === HELP ? ' ? ' : ` ${n} `
  if (n === MENU) return ` ${set.menu} F11 Menu `
  if (n === HELP) return ` ${set.help} F12 Help `
  return ` ${icons && tabIcons ? `${set.tab} ` : ''}F${n} `
}

export const logoText = ({ cols, icons }: BarLook) => (cols < WIDE_FROM ? '' : ` ${(icons ? ICONS : PLAIN).logo} pTTY `)

export const tabName = (n: number) => (n === MENU ? 'Menu: all ten consoles' : n === HELP ? 'Help: every key' : `Console ${n}`)

/** The bar as the recording shows it when the visitor arrives: the last row of console 1. */
export function recordedBar(recording: Recording) {
  const row = recording.screens['1']![0]![1].at(-1)!
  return recording.lines[row]!.replace(/<[^>]+>/g, '')
}

/** How the bar of a recording looks: read from the recording, so the page cannot show icons the program did not. */
export function lookOf(recording: Recording): BarLook & { host: string } {
  const text = recordedBar(recording)
  return {
    cols: recording.cols,
    icons: text.includes(ICONS.menu) || recording.cols < WIDE_FROM,
    tabIcons: text.includes(`${ICONS.tab} F1 `),
    host: /\S+@\S+/.exec(text)?.[0] ?? '',
  }
}
