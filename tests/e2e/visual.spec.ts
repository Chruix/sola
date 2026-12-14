import { test, expect } from '@playwright/test'
import { mkdirSync } from 'node:fs'
import { resolve } from 'node:path'

const OUT = resolve(process.cwd(), 'docs/qa/screenshots')
mkdirSync(OUT, { recursive: true })

const seed = async (page: import('@playwright/test').Page) => {
  await page.addInitScript(() => {
    localStorage.setItem('chat-demo:api-configs', JSON.stringify([
      { id: 'visual-deepseek', name: 'DeepSeek', protocol: 'deepseek', origin: 'https://api.deepseek.com',
        apiKey: 'sk-visual-only', models: ['deepseek-flash', 'deepseek-v4-pro'], model: 'deepseek-flash' },
    ]))
    localStorage.setItem('chat-demo:active-api-id', 'visual-deepseek')
  })
}

for (const theme of ['light', 'dark'] as const) {
  test('welcome screenshot ' + theme, async ({ page }) => {
    await page.emulateMedia({ colorScheme: theme })
    await seed(page)
    await page.goto('/')
    await expect(page.locator('body')).toContainText('欢迎回来')
    const bg = await page.evaluate(() => getComputedStyle(document.body).backgroundColor)
    expect(bg).toBe(theme === 'dark' ? 'rgb(21, 21, 23)' : 'rgb(255, 255, 255)')
    await page.screenshot({ path: resolve(OUT, 'welcome-' + theme + '-' + test.info().project.name + '.png') })
  })
}
