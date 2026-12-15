import { expect, test, type Page } from '@playwright/test'

const MOCK = 'http://127.0.0.1:18081'

const multiModelConfig = {
  id: 's4-openai',
  name: 'S4 OpenAI',
  protocol: 'openai',
  origin: `${MOCK}/v1`,
  apiKey: 's4-key',
  models: ['mock-gpt', 'mock-fast'],
  model: 'mock-gpt',
}

const presetSeed = [
  {
    id: 'preset-concise',
    name: '极简教练',
    content: 'Use bullet points on {{model}}',
    updatedAt: 1700000000000,
  },
]

const seed = async (page: Page) => {
  await page.addInitScript(
    ({ config, presets }) => {
      localStorage.setItem('chat-demo:api-configs', JSON.stringify([config]))
      localStorage.setItem('chat-demo:active-api-id', config.id)
      localStorage.setItem('chat-demo:system-prompt-presets', JSON.stringify(presets))
    },
    { config: multiModelConfig, presets: presetSeed }
  )
}

test.beforeEach(async ({ request }) => {
  await request.get(`${MOCK}/__reset`)
})

test('ghost chat stays out of sidebar history and clears on reload', async ({ page }) => {
  await seed(page)
  await page.goto('/')

  await page.getByRole('button', { name: '开启无痕对话' }).click()
  await expect(page.getByText('无痕对话 · 离开后自动清除，不保存记录')).toBeVisible()

  const input = page.locator('textarea').first()
  await input.fill('无痕问题不应该落盘')
  await input.press('Enter')

  await expect(page.locator('body')).toContainText('这是 OpenAI 兼容模拟回答：无痕问题不应该落盘')
  await page.reload()
  await expect(page.getByText('无痕问题不应该落盘')).toHaveCount(0)
})

test('slash command palette binds session preset and sends system prompt', async ({ page, request }) => {
  await seed(page)
  await page.goto('/')

  const input = page.locator('textarea').first()
  await input.fill('/极简')
  await expect(page.getByRole('option', { name: /极简教练/ })).toBeVisible()
  await input.press('Enter')

  await expect(page.getByText('极简教练')).toBeVisible()
  await input.fill('测试预设指令')
  await input.press('Enter')
  await expect(page.locator('body')).toContainText('这是 OpenAI 兼容模拟回答：测试预设指令')

  const last = await (await request.get(`${MOCK}/__last`)).json()
  const systemMsg = (last.body.messages ?? []).find((m: { role: string }) => m.role === 'system')
  expect(systemMsg?.content).toContain('Use bullet points on mock-gpt')
})

test('HTML code block renders sandboxed preview iframe and long code collapses', async ({ page }) => {
  await seed(page)
  await page.goto('/')

  const input = page.locator('textarea').first()
  await input.fill('请返回 __html__ 示例')
  await input.press('Enter')

  await expect(page.locator('body')).toContainText('HTML 示例与长代码测试：')
  await expect(page.getByRole('button', { name: '停止生成' })).toHaveCount(0)
  await page.getByRole('button', { name: '预览' }).click()

  const iframe = page.locator('iframe[title="html"]')
  await expect(iframe).toBeVisible()
  expect(await iframe.getAttribute('sandbox')).toBe('allow-scripts')

  const expandBtn = page.getByRole('button', { name: /展开全部（28 行）/ })
  await expect(expandBtn).toBeVisible()
  await expandBtn.scrollIntoViewIfNeeded()
  await expandBtn.click()
  await expect(page.getByRole('button', { name: '收起长代码' })).toBeVisible()
})

test('pin session, bookmark reply, search bookmarks and jump back', async ({ page }) => {
  await seed(page)
  await page.goto('/')

  const input = page.locator('textarea').first()
  await input.fill('记住这段重要回答')
  await input.press('Enter')
  await expect(page.locator('body')).toContainText('这是 OpenAI 兼容模拟回答：记住这段重要回答')

  if ((page.viewportSize()?.width ?? 1280) < 768) {
    await page.getByRole('button', { name: '打开边栏' }).click()
  }
  await page.getByRole('button', { name: '更多' }).first().click()
  await page.getByRole('menuitem', { name: '置顶' }).click()
  await expect(page.getByText('置顶').first()).toBeVisible()
  if ((page.viewportSize()?.width ?? 1280) < 768) {
    await page.getByRole('button', { name: '关闭', exact: true }).click()
  }

  // Open More menu inside assistant message
  const msgMore = page.locator('[data-message-id]').last().getByRole('button', { name: '更多' })
  await msgMore.click({ force: true })
  await page.getByRole('menuitem', { name: '收藏回复' }).click()
  await expect(page.getByText('已收藏').first()).toBeVisible()

  await page.getByRole('button', { name: '新对话' }).first().click()
  if ((page.viewportSize()?.width ?? 1280) < 768) {
    await page.getByRole('button', { name: '打开边栏' }).click()
    await page.getByRole('button', { name: '搜索对话内容' }).click()
  } else {
    await page.getByRole('button', { name: '搜索对话内容' }).first().click()
  }

  const searchDialog = page.getByRole('dialog', { name: '搜索对话内容...' })
  await searchDialog.getByRole('tab', { name: '已收藏' }).click()
  await expect(searchDialog).toContainText('这是 OpenAI 兼容模拟回答：记住这段重要回答')
  await searchDialog.getByText('记住这段重要回答').first().click()
  await expect(page.locator('body')).toContainText('这是 OpenAI 兼容模拟回答：记住这段重要回答')
})

test('2-model split compare streams two models and picks winner into branch history', async ({ page }) => {
  await seed(page)
  await page.goto('/')

  if ((page.viewportSize()?.width ?? 1280) < 768) {
    await page.getByRole('button', { name: '上传文件' }).click()
    await page.getByRole('button', { name: '双模型对比' }).click()
  } else {
    await page.getByRole('button', { name: '双模型对比' }).click()
  }
  await page.getByRole('dialog', { name: '选择对比模型 B' }).getByRole('button', { name: /mock-fast/ }).click()
  await expect(page.getByText('对比: mock-fast')).toBeVisible()

  const input = page.locator('textarea').first()
  await input.fill('并排对比问题')
  await input.press('Enter')

  await expect(page.locator('body')).toContainText('这是 OpenAI 兼容模拟回答：并排对比问题 [mock-fast]')
  const pickButtons = page.getByRole('button', { name: '采用此回答' })
  if ((page.viewportSize()?.width ?? 1280) < 768) {
    await page.getByRole('tab', { name: 'mock-fast' }).click()
    await expect(pickButtons).toHaveCount(1)
    await pickButtons.first().click()
  } else {
    expect(await pickButtons.count()).toBeGreaterThanOrEqual(2)
    await pickButtons.last().click()
  }
  await expect(page.getByText('2 / 2')).toBeVisible()
})
