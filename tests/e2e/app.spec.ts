import { test, expect, type Page } from '@playwright/test'

const OPENAI_ORIGIN = 'http://127.0.0.1:18081/v1'
const MOCK = 'http://127.0.0.1:18081'

const openAIConfig = (overrides: Record<string, unknown> = {}) => ({
  id: 'e2e-openai', name: 'E2E OpenAI', protocol: 'openai', origin: OPENAI_ORIGIN,
  apiKey: '', models: ['mock-gpt'], model: 'mock-gpt', ...overrides,
})
const deepseekConfig = () => ({
  id: 'e2e-deepseek', name: 'E2E DeepSeek', protocol: 'deepseek', origin: 'https://api.deepseek.com',
  apiKey: 'sk-test-only', models: ['deepseek-flash'], model: 'deepseek-flash',
})

const seed = async (page: Page, options: { configs?: unknown[]; active?: string; extra?: Record<string, string> } = {}) => {
  const configs = options.configs ?? [openAIConfig()]
  const active = options.active ?? (configs[0] as { id: string }).id
  await page.addInitScript(({ configs, active, extra }) => {
    localStorage.setItem('chat-demo:api-configs', JSON.stringify(configs))
    localStorage.setItem('chat-demo:active-api-id', active)
    for (const [key, value] of Object.entries(extra ?? {})) localStorage.setItem(key, value)
  }, { configs, active, extra: options.extra ?? {} })
}

test.beforeEach(async ({ request }) => { await request.get(MOCK + '/__reset') })

test('fresh boot: welcome + DeepSeek native features intact', async ({ page }) => {
  await seed(page, { configs: [deepseekConfig()] })
  await page.goto('/')
  await expect(page.locator('body')).toContainText('欢迎回来，想从哪里开始？')
  await expect(page.getByRole('button', { name: '深度思考' })).toBeVisible()
  await expect(page.getByRole('button', { name: '智能搜索' })).toBeVisible()
  await expect(page.getByRole('button', { name: '上传文件' })).toBeVisible()
})

test('OpenAI compatible: capability gating + streaming answer + strict request shape', async ({ page }) => {
  await seed(page)
  await page.goto('/')
  await expect(page.getByRole('button', { name: /深度思考/ })).toHaveCount(0)
  await expect(page.getByRole('button', { name: /智能搜索/ })).toHaveCount(0)
  await expect(page.getByRole('button', { name: /上传文件/ })).toHaveCount(0)
  const textarea = page.locator('textarea').first()
  await textarea.fill('你好 E2E')
  await textarea.press('Enter')
  await expect(page.locator('body')).toContainText('这是 OpenAI 兼容模拟回答：你好 E2E', { timeout: 15000 })
  await expect(page.locator('body')).toContainText('我先想一想。')
  const last = await page.evaluate(() => fetch('http://127.0.0.1:18081/__last').then((r) => r.json()))
  expect(last.body.messages).toEqual([
    { role: 'system', content: '你是 Chat Demo，一个乐于助人的 AI 助手。' },
    { role: 'user', content: '你好 E2E' },
  ])
  expect(last.body.stream).toBe(true)
  expect(last.body.stream_options).toEqual({ include_usage: true })
  expect(last.body).not.toHaveProperty('thinking')
  expect(last.body).not.toHaveProperty('safety_check')
  expect(last.body).not.toHaveProperty('tools')
})

test('system prompt setting is sent to OpenAI compatible API', async ({ page }) => {
  await seed(page, { extra: { 'chat-demo:system-prompt': '你是测试助手。' } })
  await page.goto('/')
  await page.locator('textarea').first().fill('系统提示词测试')
  await page.locator('textarea').first().press('Enter')
  await expect(page.locator('body')).toContainText('这是 OpenAI 兼容模拟回答：系统提示词测试')
  const last = await page.evaluate(() => fetch('http://127.0.0.1:18081/__last').then((r) => r.json()))
  expect(last.body.messages[0]).toEqual({ role: 'system', content: '你是测试助手。' })
})

test('HTTP error from provider is surfaced and not swallowed', async ({ page }) => {
  await seed(page)
  await page.goto('/')
  await page.locator('textarea').first().fill('__error__')
  await page.locator('textarea').first().press('Enter')
  await expect(page.locator('body')).toContainText('服务器繁忙', { timeout: 10000 })
})

test('theme preference: system follows matchMedia, manual override persists after reload', async ({ page }) => {
  await seed(page, { configs: [deepseekConfig()] })
  await page.emulateMedia({ colorScheme: 'dark' })
  await page.goto('/')
  await expect.poll(() => page.evaluate(() => document.body.hasAttribute('data-ds-dark-theme'))).toBe(true)
  expect(await page.evaluate(() => getComputedStyle(document.body).backgroundColor)).toBe('rgb(21, 21, 23)')
  await page.emulateMedia({ colorScheme: 'light' })
  await expect.poll(() => page.evaluate(() => document.body.hasAttribute('data-ds-dark-theme'))).toBe(false)
  await page.evaluate(() => localStorage.setItem('chat-demo:theme-preference', 'dark'))
  await page.reload()
  await expect.poll(() => page.evaluate(() => document.body.hasAttribute('data-ds-dark-theme'))).toBe(true)
  expect(await page.evaluate(() => document.documentElement.dataset.themeBoot)).toBe('dark')
})

test('mobile viewport: mobile header and no horizontal overflow', async ({ page }) => {
  await page.setViewportSize({ width: 390, height: 844 })
  await seed(page, { configs: [deepseekConfig()] })
  await page.goto('/')
  await expect(page.getByRole('button', { name: '打开边栏' })).toBeVisible()
  const overflow = await page.evaluate(() => document.documentElement.scrollWidth - document.documentElement.clientWidth)
  expect(overflow).toBeLessThanOrEqual(0)
})