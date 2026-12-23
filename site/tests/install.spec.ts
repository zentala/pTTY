/** "Install": one setting per row, the short update command first, and the way back in when pTTY is broken. */
import { expect, test } from '@playwright/test'

test('every row of the settings is one command with one sentence', async ({ page }) => {
  await page.goto('/install/')
  const rows = page.locator('#settings dl > div')
  await expect(rows.locator('dt code')).toHaveText(['ptty set', 'ptty set awake 10', 'ptty set login off', 'ptty set icons off', 'ptty set updates off'])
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

test('the login step is optional and says how to get back in', async ({ page }) => {
  await page.goto('/install/')
  const step = page.locator('.steps > li').nth(2)
  await expect(step.locator('h2')).toContainText('(optional)')
  const safe = step.locator('.safe')
  await expect(safe.locator('h3')).toHaveText('You cannot lock yourself out')
  for (const command of ['ssh -t server bash', 'ssh server COMMAND', 'ssh server ptty set login off', 'ssh server rm .tmux-persistent-console/login.sh']) {
    await expect(safe.locator('code', { hasText: command }).first()).toBeVisible()
  }
})

test('the icons step shows the bar without and with icons, each with a label of its own', async ({ page }) => {
  await page.goto('/install/')
  const step = page.locator('.steps > li').nth(3)
  await expect(step.locator('figcaption strong')).toHaveText(['Icons off', 'Icons on'])
  const gaps = await step.locator('figcaption').evaluateAll((all) =>
    all.map((caption) => caption.querySelector('span')!.getBoundingClientRect().top - caption.querySelector('strong')!.getBoundingClientRect().bottom),
  )
  for (const gap of gaps) expect(gap).toBeGreaterThanOrEqual(0)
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
