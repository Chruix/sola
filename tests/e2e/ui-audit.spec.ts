import { expect, test, type Browser, type Page } from '@playwright/test'
import { mkdirSync } from 'node:fs'
import { resolve } from 'node:path'

const stage = process.env.UI_CAPTURE_STAGE ?? 'current'
const outputRoot = resolve(process.cwd(), 'docs/qa/screenshots/ui-refactor', stage)
mkdirSync(outputRoot, { recursive: true })

const configs = {
  deepseek: {
    id: 'ui-deepseek',
    name: 'DeepSeek',
    protocol: 'deepseek',
    origin: 'https://api.deepseek.com',
    apiKey: 'sk-visual-only',
    models: ['deepseek-flash', 'deepseek-v4-pro'],
    model: 'deepseek-flash',
  },
  openai: {
    id: 'ui-openai',
    name: 'OpenAI Compatible',
    protocol: 'openai',
    origin: 'http://127.0.0.1:18081/v1',
    apiKey: '',
    models: ['mock-gpt', 'mock-reasoner'],
    model: 'mock-gpt',
  },
}

const seed = async (page: Page, protocol: keyof typeof configs) => {
  const config = configs[protocol]
  await page.addInitScript((value) => {
    localStorage.setItem('chat-demo:api-configs', JSON.stringify([value]))
    localStorage.setItem('chat-demo:active-api-id', value.id)
  }, config)
}

const openMobileSettings = async (page: Page) => {
  await page.getByRole('button', { name: '打开边栏' }).click()
  await page.getByRole('button', { name: '设置' }).click()
  await page.getByRole('dialog', { name: '设置' }).waitFor()
}

const capture = async (page: Page, name: string) => {
  await page.waitForTimeout(450)
  await expect
    .poll(() => page.evaluate(() => document.documentElement.scrollWidth - document.documentElement.clientWidth))
    .toBeLessThanOrEqual(0)
  // Windows 偶尔在覆盖已有截图时报 UNKNOWN: unknown error, open ...png；短暂重试避免整条评测误判。
  for (let attempt = 0; ; attempt += 1) {
    try {
      await page.screenshot({ path: resolve(outputRoot, name) })
      return
    } catch (error) {
      if (attempt >= 2) {
        throw error
      }
      await page.waitForTimeout(120)
    }
  }
}

const mobileContext = async (browser: Browser, theme: 'light' | 'dark') =>
  browser.newContext({
    viewport: { width: 390, height: 844 },
    deviceScaleFactor: 3,
    isMobile: true,
    hasTouch: true,
    colorScheme: theme,
    locale: 'zh-CN',
    permissions: ['clipboard-read', 'clipboard-write'],
  })

for (const theme of ['light', 'dark'] as const) {
  test(`mobile core pages ${theme}`, async ({ browser }) => {
    const context = await mobileContext(browser, theme)
    const page = await context.newPage()
    await seed(page, 'deepseek')
    await page.goto('/')
    await page.getByText('欢迎回来，想从哪里开始？').waitFor()
    await capture(page, `mobile-${theme}-welcome.png`)

    await page.getByRole('button', { name: '模型与思考' }).click()
    const effortSheet = page.getByRole('dialog', { name: '模型与思考' })
    await effortSheet.waitFor()
    await capture(page, `mobile-${theme}-model-effort.png`)
    await effortSheet.getByRole('radio', { name: '高' }).click()
    await effortSheet.getByRole('switch', { name: '智能搜索' }).click()
    await effortSheet.getByRole('button', { name: '关闭' }).first().click()
    await expect(page.getByRole('button', { name: '模型与思考' })).toHaveAttribute('data-effort', 'high')
    await capture(page, `mobile-${theme}-input-capabilities.png`)
    await page.locator('[class*="contextChip-"]').filter({ hasText: '智能搜索' }).getByRole('button', { name: '关闭' }).click()
    await page.getByRole('button', { name: '模型与思考' }).click()
    await effortSheet.waitFor()
    await effortSheet.getByRole('radio', { name: '关闭' }).click()
    await effortSheet.getByRole('button', { name: '关闭' }).first().click()

    await page.getByRole('button', { name: '上传文件' }).click()
    await page.getByRole('dialog', { name: '上传文件' }).waitFor()
    await capture(page, `mobile-${theme}-attachments.png`)
    await page.getByRole('button', { name: '关闭' }).click()

    await page.getByRole('button', { name: '打开边栏' }).click()
    await page.getByRole('button', { name: '设置' }).waitFor()
    await capture(page, `mobile-${theme}-sider.png`)
    await page.mouse.click(385, 420)

    await openMobileSettings(page)
    await capture(page, `mobile-${theme}-settings.png`)
    await page.getByRole('button', { name: /当前模型/ }).click()
    await capture(page, `mobile-${theme}-settings-model.png`)
    await page.getByRole('button', { name: 'deepseek-v4-pro' }).click()
    await expect(page.getByRole('button', { name: /当前模型/ })).toContainText('deepseek-v4-pro')
    await page.getByRole('button', { name: /当前模型/ }).click()
    await page.getByRole('button', { name: 'deepseek-flash' }).click()
    await expect(page.getByRole('button', { name: /当前模型/ })).toContainText('deepseek-flash')

    for (const [label, name] of [
      ['外观', 'appearance'],
      ['字体大小', 'font'],
      ['个性化', 'personalization'],
      ['朗读音色', 'voice'],
      ['联网搜索服务', 'search'],
    ] as const) {
      await page.getByRole('button', { name: new RegExp(label) }).click()
      await capture(page, `mobile-${theme}-settings-${name}.png`)
      await page.getByRole('button', { name: '返回' }).click()
    }

    await page.getByRole('button', { name: /数据管理/ }).click()
    await capture(page, `mobile-${theme}-settings-data.png`)
    await page.getByRole('dialog', { name: '设置' }).locator('input[type=file]').setInputFiles({
      name: 'broken.zip',
      mimeType: 'application/zip',
      buffer: Buffer.from('not a zip archive'),
    })
    await page.getByRole('status').filter({ hasText: '导入失败' }).waitFor()
    await capture(page, `mobile-${theme}-toast-error.png`)
    await expect(page.getByRole('status')).toBeHidden({ timeout: 5_000 })
    await page.getByRole('button', { name: '返回' }).click()

    await page.getByRole('button', { name: /模型与 API 管理/ }).click()
    await capture(page, `mobile-${theme}-api-settings.png`)
    await page.getByRole('button', { name: '编辑' }).first().click()
    await page.getByRole('dialog', { name: /编辑 API/ }).waitFor()
    await capture(page, `mobile-${theme}-api-editor.png`)
    await page.getByRole('dialog', { name: /编辑 API/ }).getByRole('button', { name: '关闭' }).click()
    await page.getByRole('button', { name: '返回' }).click()
    await context.close()
  })

  test(`mobile API connection states ${theme}`, async ({ browser }) => {
    const context = await mobileContext(browser, theme)
    const page = await context.newPage()
    await seed(page, 'openai')
    await page.goto('/')
    await openMobileSettings(page)
    await page.getByRole('button', { name: /模型与 API 管理/ }).click()
    await page.getByRole('button', { name: '编辑' }).first().click()
    const editor = page.getByRole('dialog', { name: /编辑 API/ })
    await editor.waitFor()

    await editor.getByRole('button', { name: '获取模型' }).click()
    const picker = page.getByRole('dialog', { name: '选择模型' })
    await picker.waitFor()
    await picker.getByRole('checkbox', { name: 'mock-gpt' }).waitFor()
    await capture(page, `mobile-${theme}-api-models.png`)
    await picker.getByRole('button', { name: '取消', exact: true }).click()

    await editor.getByRole('button', { name: '测试连接' }).click()
    await editor.getByText('连接成功').waitFor()
    await expect(editor.getByText('连接成功')).toBeInViewport()
    await capture(page, `mobile-${theme}-api-test-success.png`)

    await editor.locator('label').filter({ hasText: 'API 地址' }).locator('input').fill('http://127.0.0.1:18081/broken')
    await editor.getByRole('button', { name: '测试连接' }).click()
    await editor.getByText(/连接失败/).waitFor()
    await expect(editor.getByText(/连接失败/)).toBeInViewport()
    await capture(page, `mobile-${theme}-api-test-error.png`)

    await page.evaluate(() => document.documentElement.style.setProperty('--app-viewport-height', '560px'))
    const editorBox = await editor.boundingBox()
    expect(editorBox).not.toBeNull()
    expect(editorBox!.height).toBeLessThanOrEqual(560)
    await expect(editor.getByRole('button', { name: '测试连接' })).toBeInViewport()
    await context.close()
  })

  test(`mobile conversation ${theme}`, async ({ browser }) => {
    const context = await mobileContext(browser, theme)
    const page = await context.newPage()
    await seed(page, 'openai')
    await page.goto('/')
    await page.locator('textarea').fill('请帮我整理一份移动端界面的检查清单，并说明优先级。')
    await page.locator('textarea').press('Enter')
    await page.getByText('这是 OpenAI 兼容模拟回答：', { exact: false }).waitFor({ timeout: 15_000 })
    await capture(page, `mobile-${theme}-chat.png`)

    await page.locator('textarea').fill('请用表格、代码和公式说明移动端检查项')
    await page.locator('textarea').press('Enter')
    const richHeading = page.getByRole('heading', { name: '移动端检查清单' })
    await richHeading.waitFor({ timeout: 15_000 })
    await page.locator('.katex-display').waitFor()
    await richHeading.scrollIntoViewIfNeeded()
    await capture(page, `mobile-${theme}-rich-chat-top.png`)
    await page.locator('.katex-display').scrollIntoViewIfNeeded()
    await capture(page, `mobile-${theme}-rich-chat-bottom.png`)

    const copyButton = page.getByRole('button', { name: '复制' }).last()
    await copyButton.scrollIntoViewIfNeeded()
    await copyButton.click()
    await expect.poll(() => page.evaluate(() => navigator.clipboard.readText())).toContain('移动端检查清单')
    await capture(page, `mobile-${theme}-copy-feedback.png`)

    await page.locator('textarea').fill('请模拟一次服务异常')
    await page.locator('textarea').press('Enter')
    await page.getByText('服务器繁忙', { exact: false }).waitFor({ timeout: 10_000 })
    await capture(page, `mobile-${theme}-chat-error.png`)

    await page.getByRole('button', { name: '打开边栏' }).click()
    const drawer = page.locator('[data-mobile-drawer]')
    await drawer.getByText('请帮我整理一份移动端界面的检查清单').waitFor()
    await capture(page, `mobile-${theme}-sider-history.png`)

    await drawer.getByRole('button', { name: '更多' }).first().click()
    await page.getByRole('menu').waitFor()
    await capture(page, `mobile-${theme}-session-menu.png`)
    await page.getByRole('menuitem', { name: '删除' }).click()
    await page.getByText('删除对话').waitFor()
    await capture(page, `mobile-${theme}-delete-session-modal.png`)
    await page.getByRole('dialog').getByRole('button', { name: '取消' }).click()

    await drawer.getByRole('button', { name: '搜索对话内容' }).click()
    const searchDialog = page.getByRole('dialog', { name: '搜索对话内容...' })
    await searchDialog.getByPlaceholder('搜索对话内容...').fill('移动端')
    await searchDialog.getByText('请帮我整理一份移动端界面的检查清单').first().waitFor()
    await capture(page, `mobile-${theme}-conversation-search.png`)
    await searchDialog.getByRole('button', { name: '关闭' }).first().click()
    await page.getByRole('button', { name: '关闭', exact: true }).click()
    await expect(drawer).toBeHidden()

    await page.setViewportSize({ width: 390, height: 520 })
    await page.locator('textarea').fill('正在输入一条需要发送的消息')
    await page.locator('textarea').focus()
    await capture(page, `mobile-${theme}-keyboard-proxy.png`)
    const inputBox = await page.locator('textarea').boundingBox()
    expect(inputBox).not.toBeNull()
    expect(inputBox!.y).toBeGreaterThanOrEqual(0)
    expect(inputBox!.y + inputBox!.height).toBeLessThanOrEqual(520)
    await context.close()
  })

  test(`desktop conversation ${theme}`, async ({ browser }) => {
    const context = await browser.newContext({
      viewport: { width: 1280, height: 800 },
      colorScheme: theme,
      locale: 'zh-CN',
    })
    const page = await context.newPage()
    await seed(page, 'openai')
    await page.goto('/')
    await page.locator('textarea').fill('请用表格、代码和公式说明移动端检查项')
    await page.locator('textarea').press('Enter')
    const richHeading = page.getByRole('heading', { name: '移动端检查清单' })
    await richHeading.waitFor({ timeout: 15_000 })
    await page.locator('.katex-display').waitFor()
    await richHeading.scrollIntoViewIfNeeded()
    await capture(page, `desktop-${theme}-rich-chat.png`)
    await context.close()
  })

  test(`desktop core pages ${theme}`, async ({ browser }) => {
    const context = await browser.newContext({
      viewport: { width: 1280, height: 800 },
      colorScheme: theme,
      locale: 'zh-CN',
    })
    const page = await context.newPage()
    await seed(page, 'deepseek')
    await page.goto('/')
    await page.getByText('欢迎回来，想从哪里开始？').waitFor()
    await capture(page, `desktop-${theme}-welcome.png`)

    await page.getByRole('button', { name: '切换模型' }).click()
    await page.getByRole('menu').waitFor()
    await capture(page, `desktop-${theme}-model-menu.png`)
    await page.keyboard.press('Escape')

    await page.getByRole('button', { name: '设置' }).click()
    await page.getByRole('dialog', { name: '设置' }).waitFor()
    await capture(page, `desktop-${theme}-settings.png`)
    await page.getByRole('tab', { name: '数据管理' }).click()
    await capture(page, `desktop-${theme}-data.png`)
    await page.getByRole('tab', { name: '关于' }).click()
    await capture(page, `desktop-${theme}-about.png`)
    await page.getByRole('tab', { name: /模型与 API/ }).click()
    await page.getByRole('button', { name: '编辑' }).click()
    await page.getByRole('dialog', { name: /编辑/ }).waitFor()
    await capture(page, `desktop-${theme}-api-editor.png`)
    await context.close()
  })
}
