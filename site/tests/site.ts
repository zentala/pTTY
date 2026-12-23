/** What the specs share: the pages of the site and a few measurements. */
import type { Page } from '@playwright/test'

export const PAGES = ['/', '/install/', '/use/', '/agents/', '/compare/'] as const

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
      let count = 0
      while (walker.nextNode()) {
        const parent = walker.currentNode.parentElement!
        if (parent.closest(`${skip}, .terminal, .hidden, script, style`) || !parent.checkVisibility()) continue
        count += walker.currentNode.textContent!.split(/\s+/).filter((word) => /\w/.test(word)).length
      }
      return count
    },
    [selector, without],
  )
