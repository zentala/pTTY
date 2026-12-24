/** The visitor takes over the demo: with the mouse on the terminal, on a laptop without a connection, and by closing the window. */
import { expect, test } from '@playwright/test'
import { arrive, bar, count, demo, record, screen, step, tab, terminalWindow } from './demo'

test.describe('taking over the demo', () => {
  test.beforeEach(async ({ page }) => {
    await page.emulateMedia({ reducedMotion: 'reduce' })
    await page.goto('/', { waitUntil: 'networkidle' })
  })

  test('a drag across the terminal selects nothing', async ({ page }) => {
    await demo(page).locator('.note').scrollIntoViewIfNeeded()
    const first = await bar(page).boundingBox()
    const note = await demo(page).locator('.note').boundingBox()
    await page.mouse.move(first!.x + 3, first!.y + first!.height / 2)
    await page.mouse.down()
    await page.mouse.move(first!.x + 200, first!.y - 60, { steps: 6 })
    await page.mouse.move(note!.x + 200, note!.y + 4, { steps: 6 })
    await page.mouse.up()
    expect(await page.evaluate(() => getSelection()!.toString())).not.toMatch(/pTTY|F1|F2|\d of 480|Upgrading/)
    const select = await terminalWindow(page).evaluate((element) => getComputedStyle(element).userSelect)
    expect(select).toBe('none')
  })

  test('a tab opens when the mouse button goes down on it, wherever it comes up', async ({ page }) => {
    await arrive(page)
    const [from, to] = await Promise.all([tab(page, 4).boundingBox(), tab(page, 5).boundingBox()])
    await page.mouse.move(from!.x + from!.width / 2, from!.y + from!.height / 2)
    await page.mouse.down()
    await page.mouse.move(to!.x + to!.width / 2, to!.y + to!.height / 2, { steps: 4 })
    await page.mouse.up()
    await expect(tab(page, 4)).toHaveAttribute('data-state', 'here')
    await expect(page.locator('[data-free]')).toContainText('Console 4')
    await tab(page, 3).focus()
    await page.keyboard.press('Enter')
    await expect(tab(page, 3)).toHaveAttribute('data-state', 'here')
  })

  test('without a connection a click on the terminal is not lost: it brings the command back, and Enter connects', async ({ page }) => {
    await step(page, 2).click()
    await expect(bar(page)).toBeHidden()
    await screen(page).click()
    await expect(page.locator('[data-free]')).toHaveText('The command is back. Enter connects.')
    expect((await screen(page).innerText()).match(/ssh -t server ptty/g)).toHaveLength(2)
    await page.keyboard.press('Enter')
    await expect(demo(page)).toHaveAttribute('data-line', 'dial')
    await expect(bar(page)).toBeVisible()
    await expect(page.locator('[data-free]')).toContainText('Connected. Console 1')
  })

  test('more clicks while ssh connects change nothing: the sentence still ends with "Connected"', async ({ page }) => {
    await step(page, 2).click()
    const said = await record(page.locator('[data-free]'))
    await screen(page).click({ clickCount: 3 })
    await page.keyboard.press('Enter')
    await expect(bar(page)).toBeVisible()
    await expect(page.locator('[data-free]')).toContainText('Connected. Console 1')
    await expect(page.locator('[data-own-keys]')).toBeHidden()
    expect((await said.jsonValue()).at(-2)).toBe('Connecting.')
  })

  test('the cross closes the window; the desktop opens it again, and arrow up and Enter connect', async ({ page }) => {
    const packages = await count(page)
    await demo(page).locator('[data-close]:visible').click()
    await expect(terminalWindow(page)).toBeHidden()
    const app = demo(page).locator('[data-open]')
    await expect(app).toBeVisible()
    await expect(app).toHaveText('Terminal')
    await expect(app).toBeFocused()
    await expect(demo(page)).toHaveAttribute('data-line', 'none')
    await expect(page.locator('[data-free]')).toContainText('The server works on.')
    // By keyboard.
    await page.keyboard.press('Enter')
    await expect(terminalWindow(page)).toBeVisible()
    await expect(screen(page)).toHaveText(/^\s*you@laptop:~\$\s*$/)
    await page.keyboard.press('ArrowUp')
    await expect(screen(page)).toContainText('you@laptop:~$ ssh -t server ptty')
    await page.keyboard.press('Enter')
    await expect(bar(page)).toBeVisible()
    await expect(screen(page)).toContainText('Upgrading the system')
    expect(await count(page)).toBeGreaterThanOrEqual(packages)
    // By pointer, with the keys the page offers for a touch screen.
    await demo(page).locator('[data-close]:visible').click()
    await app.click()
    await page.locator("[data-own='up']").click()
    await expect(screen(page)).toContainText('ssh -t server ptty')
    await page.locator("[data-own='enter']").click()
    await expect(bar(page)).toBeVisible()
  })
})

test('minutes later the story still has an upgrade that runs', async ({ page }) => {
  await page.clock.install()
  await page.goto('/', { waitUntil: 'networkidle' })
  // A chosen step ends the automatic run; the server's clock goes on.
  await step(page, 1).click()
  await page.clock.fastForward('03:00')
  await expect(page.locator('[data-count]')).toHaveText('480')
  await step(page, 2).click()
  expect(await count(page)).toBeLessThan(240)
})
