import type { IconName } from './icons'

export const REPO = 'https://github.com/zentala/pTTY'
export const doc = (path: string) => `${REPO}/blob/main/${path}`
export const raw = (path: string) => `https://raw.githubusercontent.com/zentala/pTTY/main/${path}`
export const INSTALL = `curl -fsSL ${raw('install.sh')} | bash`
export const UPDATE = 'ptty update'
/** For an installation from before `ptty update` existed. */
export const UPDATE_BY_INSTALLER = `${INSTALL} -s -- --update`
export const CONNECT = 'ssh -t server ptty'
export const AUTHOR = { name: 'Paweł Żentała', href: 'https://www.linkedin.com/in/zentala' }
/** Who made pTTY. The site says no more about either than their name. */
export const AGENCY = { name: 'Żentała Agency', href: 'https://zentala.agency' }
export const DEVSTAGE = { name: 'DevStage', href: 'https://devstage.io' }
/** The line of the README that a person pastes into a coding agent. */
export const AGENT_INSTALL = `Install pTTY on this server: read ${raw('docs/install-for-agents.md')}`
/** The line that gives an agent the skill. Its name on every page: "SKILL.md for your agent". */
export const AGENT_SKILL = `Read ${raw('skills/ptty/SKILL.md')} and save it as your ptty skill.`

/** The pages after the first one, in the order of the menu. `line` is what its card says at the end of a page. */
export const PAGES: { href: string; name: string; icon: IconName; line: string }[] = [
  { href: '/install/', name: 'Install', icon: 'install', line: 'One command, then connect.' },
  { href: '/use/', name: 'Use', icon: 'use', line: 'Keys, colours, mouse, phone.' },
  { href: '/agents/', name: 'Agents', icon: 'agents', line: 'Your agent reads and types in consoles.' },
  { href: '/compare/', name: 'Compare', icon: 'compare', line: 'Plain SSH, pTTY or Herdr TUI?' },
]
