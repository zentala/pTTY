/** "Install": one setting per row, the short update command first, and the way back in when pTTY is broken. */
import { expect, test, type Page } from '@playwright/test'

/** The optional settings are closed rows; open one by its name. */
const open = (page: Page, title: string) => page.locator('#settings summary', { hasText: title }).click()

test('every row of the settings is one command with one sentence', async ({ page }) => {
  await page.goto('/install/')
  await open(page, 'Other settings')
  const rows = page.locator('#settings .setting').last().locator('dl > div')
  await expect(rows.locator('dt code')).toHaveText(['ptty set', 'ptty set awake 10', 'ptty set updates off'])
  await expect(rows.locator('dd code')).toHaveCount(0)
})

test('the update is `ptty update`, and the installer line is the second way', async ({ page }) => {
  await page.goto('/install/')
  const copies = await page.locator('.update [data-copy]').evaluateAll((all) => all.map((button) => button.getAttribute('data-copy')))
  expect(copies).toHaveLength(2)
  expect(copies[0]).toBe('ptty update')
  expect(copies[1]).toMatch(/install\.sh \| bash -s -- --update$/)
  await expect(page.locator('.update')).toContainText('ptty update --check')
  await expect(page.locator('.update')).toContainText('ptty set updates off')
  await expect(page.locator('.update')).toContainText('sends nothing about you')
})

test('three numbered steps: install, connect, look around', async ({ page }) => {
  await page.goto('/install/')
  await expect(page.locator('ol.steps > li > h2')).toHaveText(['Install on the server', 'Connect from your computer', 'Look around'])
  await expect(page.locator('ol.steps > li').nth(1)).toContainText('you@203.0.113.5')
  await expect(page.locator('ol.steps > li').nth(2).locator('.look .key')).toHaveText(['Ctrl', 'F2', 'Ctrl', 'F12'])
  const care = await page.locator('#care [data-copy]').evaluateAll((all) => all.map((button) => button.getAttribute('data-copy')))
  expect(care).toEqual(expect.arrayContaining(['ptty doctor', 'ptty uninstall --yes']))
})

test('a command that stands alone has the same width as every other one', async ({ page, viewport }) => {
  test.skip(viewport!.width < 1000, 'on a phone every command fills the column')
  await page.goto('/install/')
  await open(page, 'A shorter way to connect')
  const widths = await page.locator('ol.steps > li > .command, .login > .command, .update > .command').evaluateAll((all) => all.map((box) => Math.round(box.getBoundingClientRect().width)))
  expect(widths).toHaveLength(4)
  expect(new Set(widths).size).toBe(1)
})

test('what a newcomer does not need stays folded, and opens', async ({ page }) => {
  await page.goto('/install/')
  const more = page.locator('ol.steps details')
  await expect(more.getByText('Your tmux must be 3.2 or newer.')).toBeHidden()
  await more.locator('summary').click()
  await expect(more.getByText('Your tmux must be 3.2 or newer.')).toBeVisible()
})

test('the settings stand apart from the steps, and the login setting says how to get back in', async ({ page }) => {
  await page.goto('/install/')
  await expect(page.locator('#settings')).toContainText('pTTY works without any of them.')
  await expect(page.locator('#settings h3')).toHaveText(['A shorter way to connect', 'Icons in the bar', 'Other settings'])
  // Nobody needs them on the first day: three lines, closed.
  await expect(page.locator('#settings details[open]')).toHaveCount(0)
  await open(page, 'A shorter way to connect')
  const safe = page.locator('#settings .safe')
  await expect(safe.locator('h4')).toHaveText('You cannot lock yourself out')
  for (const command of ['ssh -t server bash', 'ssh server COMMAND', 'ssh server ptty set login off', 'ssh server rm .tmux-persistent-console/login.sh']) {
    await expect(safe.locator('code', { hasText: command }).first()).toBeVisible()
  }
})

test('the icons setting is two panels, each a picture of the bar above its own switch, then a test line', async ({ page }) => {
  await page.goto('/install/')
  await open(page, 'Icons in the bar')
  const step = page.locator('#settings .icons')
  await expect(step.locator('figcaption')).toHaveText(['Without icons', 'With icons'])
  const switches = await step.locator('figure [data-copy]').evaluateAll((all) => all.map((button) => button.getAttribute('data-copy')))
  expect(switches).toEqual(['ptty set icons off', 'ptty set icons on'])
  await expect(step).toContainText('the setting holds for every device')
  await expect(step).toContainText(/Under 70\u00a0columns, as on a\s+phone, pTTY shows no icon\./)
  expect(await step.locator('.test [data-copy]').getAttribute('data-copy')).toBe(String.raw`printf '\363\260\242\251\n'`)
  await expect(step.locator('.test .glyph')).toHaveText('\u{f08a9}')
  await expect(step.locator('.test')).toContainText('A box or a question mark means: leave icons off')
  const tabs = await step.locator('figure').evaluateAll((all) => all.map((figure) => figure.querySelector('[data-tab="1"]')!.textContent!.trim()))
  expect(tabs[0]).toBe('F1')
  expect(tabs[1]).toMatch(/^\S F1$/u)
})

test('the comparison names its three columns in its title, here and on the cards of the other pages', async ({ page }) => {
  await page.goto('/compare/')
  await expect(page.locator('h1')).toHaveText('Plain SSH, pTTY or Herdr TUI?')
  await page.goto('/install/')
  await expect(page.locator('a.card[href="/compare/"]')).toContainText('Plain SSH, pTTY or Herdr TUI?')
})
