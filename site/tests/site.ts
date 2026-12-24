/** What the specs share: the pages of the site and a few measurements. */
import type { Page } from '@playwright/test'

export const PAGES = ['/', '/install/', '/use/', '/agents/', '/compare/'] as const
/** The internal page of components: built and tested, but not in the menu and not in the sitemap. */
export const KIT = '/kit/'
/** The words for a state of the SSH line: the same ones on the first page and on "Use". */
export const LINE = { none: 'Not connected', dial: 'Connecting', on: 'Connected', lost: 'Connection lost' } as const

/**
 * A sleeping console's tab is dark in pTTY, and the page shows the program's own colours.
 * The tab is a button with a spoken name; the accessibility check leaves its picture out.
 */
export const ASLEEP_TAB = ".tab[data-state='asleep']"

/** How far the page is wider than its window. Zero or less is right. */
export const overflow = (page: Page) =>
  page.evaluate(() => document.documentElement.scrollWidth - document.documentElement.clientWidth)

/** The number of different rounded heights among the visible elements of a selector. */
export const heights = (page: Page, selector: string) =>
  page
    .locator(`${selector}:visible`)
    .evaluateAll((all) => [...new Set(all.map((element) => Math.round(element.getBoundingClientRect().height)))])

/** Words a visitor can read in `selector`, without terminals and hidden text. */
export const words = (page: Page, selector: string, without: string) =>
  page.evaluate(
    ([inside, skip]) => {
      const walker = document.createTreeWalker(document.querySelector(inside!)!, NodeFilter.SHOW_TEXT)
      const wordsIn = (text: string) => text.split(/\s+/).filter((word) => /\w/.test(word)).length
      // A command is cut into pieces so that it can wrap: count it as it reads, once.
      const commands = new Set<Element>()
      let count = 0
      while (walker.nextNode()) {
        const parent = walker.currentNode.parentElement!
        if (parent.closest(`${skip}, .terminal, .hidden, script, style`) || !parent.checkVisibility()) continue
        const command = parent.closest('.command code')
        if (command) commands.add(command)
        else count += wordsIn(walker.currentNode.textContent!)
      }
      for (const command of commands) count += wordsIn(command.textContent!)
      return count
    },
    [selector, without],
  )
