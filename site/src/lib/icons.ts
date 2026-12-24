/**
 * The page's one icon set: Lucide, read as text at build time, so the page loads
 * no icon library. A name here is a meaning, and each meaning has one picture.
 * Three pictures are not Lucide's: see src/icons/README.md.
 */
import activity from 'lucide-static/icons/activity.svg?raw'
import arrowRight from 'lucide-static/icons/arrow-right.svg?raw'
import bed from 'lucide-static/icons/bed.svg?raw'
import bellRing from 'lucide-static/icons/bell-ring.svg?raw'
import bookOpen from 'lucide-static/icons/book-open.svg?raw'
import bot from 'lucide-static/icons/bot.svg?raw'
import bug from 'lucide-static/icons/bug.svg?raw'
import check from 'lucide-static/icons/check.svg?raw'
import chevronLeft from 'lucide-static/icons/chevron-left.svg?raw'
import chevronRight from 'lucide-static/icons/chevron-right.svg?raw'
import circle from 'lucide-static/icons/circle.svg?raw'
import copy from 'lucide-static/icons/copy.svg?raw'
import download from 'lucide-static/icons/download.svg?raw'
import eye from 'lucide-static/icons/eye.svg?raw'
import fileText from 'lucide-static/icons/file-text.svg?raw'
import hardDrive from 'lucide-static/icons/hard-drive.svg?raw'
import history from 'lucide-static/icons/history.svg?raw'
import keyboard from 'lucide-static/icons/keyboard.svg?raw'
import laptop from 'lucide-static/icons/laptop.svg?raw'
import layoutPanelLeft from 'lucide-static/icons/layout-panel-left.svg?raw'
import logOut from 'lucide-static/icons/log-out.svg?raw'
import minus from 'lucide-static/icons/minus.svg?raw'
import monitor from 'lucide-static/icons/monitor.svg?raw'
import moon from 'lucide-static/icons/moon.svg?raw'
import mouse from 'lucide-static/icons/mouse.svg?raw'
import mousePointer from 'lucide-static/icons/mouse-pointer-2.svg?raw'
import pause from 'lucide-static/icons/pause.svg?raw'
import play from 'lucide-static/icons/play.svg?raw'
import plug from 'lucide-static/icons/plug.svg?raw'
import refreshCw from 'lucide-static/icons/refresh-cw.svg?raw'
import rotateCcw from 'lucide-static/icons/rotate-ccw.svg?raw'
import scale from 'lucide-static/icons/scale.svg?raw'
import scrollText from 'lucide-static/icons/scroll-text.svg?raw'
import server from 'lucide-static/icons/server.svg?raw'
import shieldCheck from 'lucide-static/icons/shield-check.svg?raw'
import sliders from 'lucide-static/icons/sliders-horizontal.svg?raw'
import smartphone from 'lucide-static/icons/smartphone.svg?raw'
import square from 'lucide-static/icons/square.svg?raw'
import squareTerminal from 'lucide-static/icons/square-terminal.svg?raw'
import star from 'lucide-static/icons/star.svg?raw'
import stethoscope from 'lucide-static/icons/stethoscope.svg?raw'
import sun from 'lucide-static/icons/sun.svg?raw'
import trash from 'lucide-static/icons/trash-2.svg?raw'
import unplug from 'lucide-static/icons/unplug.svg?raw'
import x from 'lucide-static/icons/x.svg?raw'
import logo from '../icons/console-network.svg?raw'
import github from '../icons/github.svg?raw'
import linkedin from '../icons/linkedin.svg?raw'

const ICONS = {
  logo,
  github,
  linkedin,
  star,
  install: download,
  use: keyboard,
  agents: bot,
  compare: scale,
  panes: layoutPanelLeft,
  copy,
  yes: check,
  no: minus,
  ends: x,
  play,
  pause,
  replay: rotateCcw,
  back: chevronLeft,
  forward: chevronRight,
  cut: unplug,
  connect: plug,
  next: arrowRight,
  here: eye,
  'needs-you': bellRing,
  running: activity,
  idle: circle,
  asleep: bed,
  laptop,
  server,
  terminal: squareTerminal,
  'window-low': minus,
  'window-full': square,
  'window-close': x,
  phone: smartphone,
  mouse,
  pointer: mousePointer,
  leave: logOut,
  skill: fileText,
  guide: bookOpen,
  settings: sliders,
  update: refreshCw,
  doctor: stethoscope,
  remove: trash,
  size: hardDrive,
  issues: bug,
  changelog: history,
  license: scrollText,
  privacy: shieldCheck,
  system: monitor,
  light: sun,
  dark: moon,
} as const

export type IconName = keyof typeof ICONS
export const ICON_NAMES = Object.keys(ICONS) as IconName[]

/** The picture as an <svg> element that screen readers skip: the word next to it says it. */
export function icon(name: IconName, className = '') {
  const svg = ICONS[name].replace(/<!--[\s\S]*?-->/g, '').trim()
  // Only the <svg> tag loses its size: shapes inside keep their own width and height.
  const bare = svg.replace(/<svg[^>]*>/, (tag) => tag.replace(/\s(class|width|height|id)="[^"]*"/g, ''))
  // The name is a class too, so a control can move its icon the way the icon points.
  const classes = `icon icon-${name} ${className}`.trim()
  return bare.replace('<svg', `<svg class="${classes}" aria-hidden="true" focusable="false"`)
}
