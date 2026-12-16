import { test, expect, type Page } from '@playwright/test'
import { resolve } from 'node:path'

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
  await expect(page.getByRole('button', { name: '上传文件' })).toBeVisible()
  if ((page.viewportSize()?.width ?? 1280) < 768) {
    await expect(page.getByRole('button', { name: '模型与思考' })).toBeVisible()
    await page.getByRole('button', { name: '上传文件' }).click()
    const sheet = page.getByRole('dialog', { name: '上传文件' })
    await expect(sheet.getByRole('button', { name: '深度思考' })).toBeVisible()
    await expect(sheet.getByRole('button', { name: '智能搜索' })).toBeVisible()
    await page.keyboard.press('Escape')
  } else {
    await expect(page.getByRole('button', { name: '深度思考' })).toBeVisible()
    await expect(page.getByRole('button', { name: '智能搜索' })).toBeVisible()
  }
})

test('OpenAI compatible: capability gating + streaming answer + strict request shape', async ({ page }) => {
  await seed(page)
  await page.goto('/')
  await expect(page.getByRole('button', { name: /深度思考/ })).toHaveCount(0)
  await expect(page.getByRole('button', { name: /智能搜索/ })).toHaveCount(0)
  await expect(page.getByRole('button', { name: /上传文件/ })).toHaveCount(1)
  const textarea = page.locator('textarea').first()
  await textarea.fill('你好 E2E')
  await textarea.press('Enter')
  await expect(page.locator('body')).toContainText('这是 OpenAI 兼容模拟回答：你好 E2E', { timeout: 15000 })
  await expect(page.locator('body')).toContainText('我先想一想。')
  const last = await page.evaluate(() => fetch('http://127.0.0.1:18081/__last').then((r) => r.json()))
  expect(last.body.messages).toEqual([
    { role: 'system', content: '你是 Sola，一个克制、清晰、乐于助人的 AI 助手。' },
    { role: 'user', content: '你好 E2E' },
  ])
  expect(last.body.stream).toBe(true)
  expect(last.body.stream_options).toEqual({ include_usage: true })
  expect(last.body).not.toHaveProperty('thinking')
  expect(last.body).not.toHaveProperty('safety_check')
  expect(last.body).not.toHaveProperty('tools')
})

test('OpenAI non-reasoning model ignores stale thinking preference', async ({ page }) => {
  await seed(page, { extra: { 'chat-demo:thinking': 'true' } })
  await page.goto('/')
  await page.locator('textarea').first().fill('检查思考门控')
  await page.locator('textarea').first().press('Enter')
  await expect(page.locator('body')).toContainText('这是 OpenAI 兼容模拟回答：检查思考门控', { timeout: 15000 })
  const last = await page.evaluate(() => fetch('http://127.0.0.1:18081/__last').then((r) => r.json()))
  expect(last.body).not.toHaveProperty('reasoning_effort')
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
  expect(await page.evaluate(() => getComputedStyle(document.body).backgroundColor)).toBe('rgb(0, 0, 0)')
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

test('local document upload: text content is parsed into OpenAI request', async ({ page }) => {
  await seed(page, { configs: [openAIConfig({ model: 'gpt-4o-mini', models: ['gpt-4o-mini'] })], extra: {} })
  await page.goto('/')
  const input = page.locator('input[type=file]').first()
  await input.setInputFiles(resolve(process.cwd(), 'tests/fixtures/sample.txt'))
  await page.locator('textarea').first().fill('读一下这个文件')
  await page.locator('textarea').first().press('Enter')
  await expect(page.locator('body')).toContainText('这是 OpenAI 兼容模拟回答：', { timeout: 15000 })
  await expect(page.locator('body')).toContainText('Hello TXT file content 2026')
  const last = await page.evaluate(() => fetch('http://127.0.0.1:18081/__last').then((r) => r.json()))
  const messageText = JSON.stringify(last.body.messages)
  expect(messageText).toContain('Hello TXT file content 2026')
  expect(messageText).toContain('sample.txt')
})

for (const [fixture, expected] of [
  ['sample.pdf', 'Hello PDF 2026'],
  ['sample.docx', '你好 Word 文档 2026'],
] as const) {
  test('local document upload: ' + fixture + ' content is parsed in browser', async ({ page }) => {
    await seed(page, { configs: [openAIConfig({ model: 'gpt-4o-mini', models: ['gpt-4o-mini'] })], extra: {} })
    await page.goto('/')
    await page.locator('input[type=file]').first().setInputFiles(resolve(process.cwd(), 'tests/fixtures/' + fixture))
    await page.locator('textarea').first().fill('读文件 ' + fixture)
    await page.locator('textarea').first().press('Enter')
    await expect(page.locator('body')).toContainText('这是 OpenAI 兼容模拟回答：', { timeout: 15000 })
    await expect(page.locator('body')).toContainText(expected)
    const last = await page.evaluate(() => fetch('http://127.0.0.1:18081/__last').then((r) => r.json()))
    expect(JSON.stringify(last.body.messages)).toContain(expected)
  })
}
test('custom search service results enter system context when search enabled on OpenAI', async ({ page }) => {
  await seed(page, { configs: [openAIConfig()], extra: { 'chat-demo:search': 'true', 'chat-demo:search-service': JSON.stringify({ provider: 'custom', endpoint: 'http://127.0.0.1:18081/search', apiKey: '' }) } })
  await page.goto('/')
  await page.locator('textarea').first().fill('搜索一个问题')
  await page.locator('textarea').first().press('Enter')
  await expect(page.locator('body')).toContainText('这是 OpenAI 兼容模拟回答：', { timeout: 15000 })
  const last = await page.evaluate(() => fetch('http://127.0.0.1:18081/__last').then((r) => r.json()))
  expect(JSON.stringify(last.body.messages)).toContain('Search Result A')
  expect(JSON.stringify(last.body.messages)).toContain('[联网搜索结果')
  expect(JSON.stringify(last.body.messages)).toContain('This is page content A')
})
test('DeepSeek v4-pro: omits unsupported server tools/title and succeeds', async ({ page }) => {
  const config = {
    id: 'e2e-v4', name: 'DeepSeek V4 Pro', protocol: 'deepseek', origin: 'http://127.0.0.1:18081',
    apiKey: 'sk-test', models: ['deepseek-v4-pro'], model: 'deepseek-v4-pro',
  }
  await seed(page, { configs: [config] })
  await page.goto('/')
  await expect(page.getByRole('button', { name: /智能搜索/ })).toHaveCount(0)
  await page.locator('textarea').first().fill('你好 v4')
  await page.locator('textarea').first().press('Enter')
  await expect(page.locator('body')).toContainText('DeepSeek v4-pro 模拟回答', { timeout: 15000 })
  const last = await page.evaluate(() => fetch('http://127.0.0.1:18081/__last').then((r) => r.json()))
  expect(last.body.model).toBe('deepseek-v4-pro')
  expect(last.body.tools).toBeUndefined()
  expect(last.body.title).toBeUndefined()
})

test('mobile idle attachment button opens a viewport-bound sheet', async ({ page }) => {
  await page.setViewportSize({ width: 390, height: 844 })
  await seed(page)
  await page.goto('/')
  await page.locator('textarea').first().fill('附件入口测试')
  await page.locator('textarea').first().press('Enter')
  await expect(page.locator('body')).toContainText('这是 OpenAI 兼容模拟回答：附件入口测试', { timeout: 15000 })
  await page.getByRole('button', { name: '上传文件' }).click()
  const sheet = page.getByRole('dialog', { name: '上传文件' }).locator('div').first()
  await expect(sheet).toBeVisible()
  await page.evaluate(() => document.documentElement.style.setProperty('--app-viewport-height', '420px'))
  const box = await sheet.boundingBox()
  expect(box).not.toBeNull()
  expect(box!.y).toBeGreaterThanOrEqual(0)
  expect(box!.y + box!.height).toBeLessThanOrEqual(420)
})

test('voice settings hide unavailable system ASR and keep system TTS', async ({ page }) => {
  await page.setViewportSize({ width: 390, height: 844 })
  await seed(page, { configs: [deepseekConfig()] })
  await page.goto('/')
  await page.getByRole('button', { name: '打开边栏' }).click()
  await page.getByRole('button', { name: '设置' }).click()
  await page.getByRole('button', { name: '朗读音色' }).click()
  await page.getByRole('button', { name: '语音识别（ASR）' }).click()
  await expect(
    page.getByRole('listbox', { name: '语音识别（ASR）' }).getByRole('option', { name: '系统语音' })
  ).toHaveCount(0)
  await page.keyboard.press('Escape')
  await page.getByRole('button', { name: '语音合成（TTS）' }).click()
  await expect(
    page.getByRole('listbox', { name: '语音合成（TTS）' }).getByRole('option', { name: '系统语音' })
  ).toHaveCount(1)
})

test('mobile settings restore root scroll position and follow visual viewport height', async ({ page }) => {
  await page.setViewportSize({ width: 390, height: 844 })
  await seed(page, { configs: [deepseekConfig()] })
  await page.goto('/')
  await page.getByRole('button', { name: '打开边栏' }).click()
  await page.getByRole('button', { name: '设置' }).click()
  const dialog = page.getByRole('dialog', { name: '设置' })
  const rootContent = dialog.getByText('本机用户').locator('..').locator('..')
  // Playwright 的 click 会自动 scrollIntoView；先滚到目标行，再固定测量起点，避免点击本身改变 scrollTop。
  await page.getByRole('button', { name: '朗读音色' }).scrollIntoViewIfNeeded()
  await rootContent.evaluate((element) => {
    element.scrollTop = 420
  })
  const before = await rootContent.evaluate((element) => element.scrollTop)
  expect(before).toBeGreaterThan(200)
  await page.getByRole('button', { name: '朗读音色' }).click()
  await page.getByRole('button', { name: '返回' }).click()
  await expect
    .poll(() => dialog.getByText('本机用户').locator('..').locator('..').evaluate((element) => element.scrollTop))
    .toBeGreaterThan(before - 20)
  await page.evaluate(() => document.documentElement.style.setProperty('--app-viewport-height', '520px'))
  const overlayBox = await dialog.boundingBox()
  expect(overlayBox).not.toBeNull()
  expect(overlayBox!.height).toBeCloseTo(520, 0)
})

test('iOS native shell reserves top safe area for session content', async ({ page }) => {
  await page.setViewportSize({ width: 390, height: 844 })
  await seed(page)
  await page.goto('/')
  await page.evaluate(() => {
    document.documentElement.dataset.nativeShell = 'ios'
  })
  await page.locator('textarea').first().fill('原生顶栏安全区')
  await page.locator('textarea').first().press('Enter')
  await expect(page.locator('body')).toContainText('这是 OpenAI 兼容模拟回答：原生顶栏安全区', { timeout: 15000 })
  const paddingTop = await page
    .locator('main > div > div')
    .filter({ has: page.locator('textarea') })
    .first()
    .evaluate((element) => parseFloat(getComputedStyle(element).paddingTop))
  expect(paddingTop).toBeGreaterThanOrEqual(46)
})
