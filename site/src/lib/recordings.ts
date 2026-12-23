/**
 * The recorded screens, by page and by width. The only place that names the
 * files, and only for code that runs at build time: a page loads its recording
 * from /<name>-<cols>.json.
 */
import screensWide from '../data/screens-120.json'
import screensNarrow from '../data/screens-48.json'
import stageWide from '../data/stage-120.json'
import stageNarrow from '../data/stage-48.json'
import type { Recording } from './screens'

const typed = (data: unknown) => data as Recording

/** "Use": every console, the manager, the help, a lost connection, the note after exit. */
export const SCREENS = { wide: typed(screensWide), narrow: typed(screensNarrow) }
/** The demo of the first page: a new server with four consoles awake. */
export const STAGE = { wide: typed(stageWide), narrow: typed(stageNarrow) }
