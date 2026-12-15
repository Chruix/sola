import { expect, test, type Page } from '@playwright/test'

const MOCK = 'http://127.0.0.1:18081'

const openAIConfig = (overrides: Record<string, unknown> = {}) => ({
  id: 'p10-openai',
  name: 'P10 OpenAI',
  protocol: 'openai',
  origin: 'http://127.0.0.1:18081/v1',
  apiKey: 'p10-test-key',
  models: ['mock-gpt'],
  model: 'mock-gpt',
  ...overrides,
})

const seed = async (page: Page, config = openAIConfig()) => {
  await page.addInitScript((value) => {
    localStorage.setItem('chat-demo:api-configs', JSON.stringify([value]))
    localStorage.setItem('chat-demo:active-api-id', value.id)
  }, config)
}

const openSettings = async (page: Page) => {
  if ((page.viewportSize()?.width ?? 1280) < 768) {
    await page.getByRole('button', { name: '打开边栏' }).click()
  }
  await page.getByRole('button', { name: '设置' }).click()
  await page.getByRole('dialog', { name: '设置' }).waitFor()
}

const openPersonalSettings = async (page: Page) => {
  await openSettings(page)
  if ((page.viewportSize()?.width ?? 1280) < 768) {
    await page.getByRole('button', { name: /个性化/ }).click()
  }
  await page.getByText('系统提示词').first().scrollIntoViewIfNeeded()
}

const openApiSettings = async (page: Page) => {
  await openSettings(page)
  const dialog = page.getByRole('dialog', { name: '设置' })
  if ((page.viewportSize()?.width ?? 1280) < 768) {
    await dialog.getByRole('button', { name: /模型与 API 管理/ }).click()
  } else {
    await dialog.getByRole('tab', { name: /模型与 API/ }).click()
  }
}

test.beforeEach(async ({ request }) => {
  await request.get(MOCK + '/__reset')
})

test('system prompt library: create, activate, variables, delete', async ({ page }) => {
  await seed(page)
  await page.goto('/')
  await openPersonalSettings(page)

  const settingsDialog = page.getByRole('dialog', { name: '设置' })
  await settingsDialog.getByRole('button', { name: '新建提示词' }).click()
  const editor = page.getByRole('dialog', { name: '新建提示词' })
  await editor.getByLabel('名称').fill('翻译助手')
  await editor.getByLabel('提示词内容').fill('你是翻译助手。今天是 {{date}}，当前模型是 {{model}}。')
  await editor.getByRole('button', { name: '确定' }).click()
  await expect(editor).toHaveCount(0)

  await expect(settingsDialog.getByText('翻译助手').first()).toBeVisible()
  await expect(settingsDialog.getByText('使用中').first()).toBeVisible()

  // Close settings (Escape), send a message and check the substituted prompt reached the API.
  await page.keyboard.press('Escape')
  await page.locator('textarea').first().fill('提示词库变量测试')
  await page.locator('textarea').first().press('Enter')
  await expect(page.locator('body')).toContainText('这是 OpenAI 兼容模拟回答：提示词库变量测试', { timeout: 15000 })
  const last = await page.evaluate(() => fetch('http://127.0.0.1:18081/__last').then((r) => r.json()))
  expect(last.body.messages[0].role).toBe('system')
  expect(last.body.messages[0].content).toMatch(/^你是翻译助手。今天是 \d{4}-\d{2}-\d{2}，当前模型是 mock-gpt。$/)
  expect(last.body.messages[0].content).not.toContain('{{')

  // The chosen prompt persisted after reload.
  await page.reload()
  await openPersonalSettings(page)
  const dialog2 = page.getByRole('dialog', { name: '设置' })
  await expect(dialog2.getByText('翻译助手').first()).toBeVisible()
  await expect(dialog2.getByText('使用中').first()).toBeVisible()

  // Delete the active prompt -> falls back to the default prompt.
  await dialog2.getByRole('button', { name: '删除' }).last().click()
  const confirm = page.getByRole('dialog', { name: '删除这条提示词？' })
  await confirm.getByRole('button', { name: '删除' }).click()
  await expect(dialog2.getByText('翻译助手')).toHaveCount(0)
})

test('model picker: fetch, search, check/uncheck, update list', async ({ page }) => {
  await seed(page)
  await page.goto('/')
  await openApiSettings(page)

  const settingsDialog = page.getByRole('dialog', { name: '设置' })
  await settingsDialog.getByRole('button', { name: '编辑' }).first().click()
  const editor = page.getByRole('dialog', { name: '编辑 API' })
  const modelInput = editor.getByLabel('模型', { exact: true })

  await editor.getByRole('button', { name: '获取模型' }).click()
  const picker = page.getByRole('dialog', { name: '选择模型' })
  await picker.waitFor()
  await expect(picker.getByRole('checkbox', { name: 'mock-gpt' })).toBeChecked()
  await expect(picker.getByRole('checkbox', { name: 'mock-reasoner' })).not.toBeChecked()

  await picker.getByLabel('搜索模型').fill('reason')
  await expect(picker.getByRole('checkbox', { name: 'mock-gpt' })).toHaveCount(0)
  await picker.getByRole('checkbox', { name: 'mock-reasoner' }).check()
  await picker.getByRole('button', { name: '更新列表' }).click()
  await expect(picker).toHaveCount(0)
  await expect(modelInput).toHaveValue('mock-gpt, mock-reasoner')

  await editor.getByRole('button', { name: '获取模型' }).click()
  const picker2 = page.getByRole('dialog', { name: '选择模型' })
  await picker2.waitFor()
  await expect(picker2.getByRole('checkbox', { name: 'mock-gpt' })).toBeChecked()
  await expect(picker2.getByRole('checkbox', { name: 'mock-reasoner' })).toBeChecked()
  await picker2.getByRole('checkbox', { name: 'mock-gpt' }).uncheck()
  await picker2.getByRole('button', { name: '更新列表' }).click()
  await expect(modelInput).toHaveValue('mock-reasoner')

  await editor.getByRole('button', { name: '确定' }).click()
  const saved = await page.evaluate(() => JSON.parse(localStorage.getItem('chat-demo:api-configs') ?? '[]')[0])
  expect(saved.models).toEqual(['mock-reasoner'])
})
