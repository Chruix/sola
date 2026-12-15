import { expect, test, type Page } from '@playwright/test'

const MOCK = 'http://127.0.0.1:18081'

const config = {
  id: 's5-openai',
  name: 'S5 OpenAI',
  protocol: 'openai',
  origin: `${MOCK}/v1`,
  apiKey: 's5-key',
  models: ['mock-gpt'],
  model: 'mock-gpt',
}

const seed = async (page: Page, { iosShell = false }: { iosShell?: boolean } = {}) => {
  await page.addInitScript(
    ({ cfg, ios }) => {
      localStorage.setItem('chat-demo:api-configs', JSON.stringify([cfg]))
      localStorage.setItem('chat-demo:active-api-id', cfg.id)
      if (ios) {
        const applyShell = () => {
          if (document.documentElement) {
            document.documentElement.dataset.nativeShell = 'ios'
            return true
          }
          return false
        }
        if (!applyShell()) {
          new MutationObserver((_, obs) => {
            if (applyShell()) {
              obs.disconnect()
            }
          }).observe(document, { childList: true, subtree: true })
        }
      }
    },
    { cfg: config, ios: iosShell }
  )
}

const openSettings = async (page: Page) => {
  if ((page.viewportSize()?.width ?? 1280) < 768) {
    await page.getByRole('button', { name: '打开边栏' }).click()
  }
  await page.getByRole('button', { name: '设置' }).click()
  await page.getByRole('dialog', { name: '设置' }).waitFor()
}

test.beforeEach(async ({ request }) => {
  await request.get(`${MOCK}/__reset`)
})

test('encrypted WebDAV sync toggle defaults off and persists configuration', async ({ page }) => {
  await seed(page)
  await page.goto('/')
  await openSettings(page)

  const dialog = page.getByRole('dialog', { name: '设置' })
  if ((page.viewportSize()?.width ?? 1280) < 768) {
    await dialog.getByRole('button', { name: /数据管理/ }).click()
  } else {
    await dialog.getByRole('tab', { name: /数据管理/ }).click()
  }

  const toggle = dialog.getByRole('button', { name: '已关闭' }).first()
  await expect(toggle).toHaveAttribute('aria-pressed', 'false')
  await expect(dialog.getByLabel('WebDAV 目录地址')).toHaveCount(0)

  await toggle.click()
  await expect(dialog.getByLabel('WebDAV 目录地址')).toBeVisible()
  await dialog.getByLabel('WebDAV 目录地址').fill('https://dav.example.com/sola')

  await page.reload()
  await openSettings(page)
  const dialog2 = page.getByRole('dialog', { name: '设置' })
  if ((page.viewportSize()?.width ?? 1280) < 768) {
    await dialog2.getByRole('button', { name: /数据管理/ }).click()
  } else {
    await dialog2.getByRole('tab', { name: /数据管理/ }).click()
  }
  await expect(dialog2.getByLabel('WebDAV 目录地址')).toHaveValue('https://dav.example.com/sola')
})

test('opt-in HTTP MCP tools list tools and execute /tool command against mock RPC', async ({ page, request }) => {
  await seed(page)
  await page.goto('/')
  await openSettings(page)

  const dialog = page.getByRole('dialog', { name: '设置' })
  if ((page.viewportSize()?.width ?? 1280) < 768) {
    await dialog.getByRole('button', { name: /基础模型参数/ }).click()
  } else {
    await dialog.getByRole('tab', { name: /通用与外观/ }).click()
  }

  const mcpRow = dialog.locator('div').filter({ hasText: '启用远程 HTTP MCP 工具' }).first()
  await mcpRow.getByRole('button', { name: /已关闭/ }).click()
  await dialog.getByLabel('MCP JSON-RPC 地址').fill(`${MOCK}/mcp`)
  await dialog.getByRole('button', { name: '读取工具列表' }).click()
  await expect(dialog.getByText('echo_time')).toBeVisible()

  if ((page.viewportSize()?.width ?? 1280) < 768) {
    await dialog.getByRole('button', { name: '返回' }).click()
    await dialog.getByRole('button', { name: '关闭', exact: true }).click()
  } else {
    await dialog.getByRole('button', { name: '关闭', exact: true }).click()
  }
  await expect(dialog).toBeHidden()

  const textarea = page.locator('textarea').first()
  await textarea.fill('/tool echo_time {}')
  await textarea.press('Enter')
  await expect(page.locator('body')).toContainText('这是 OpenAI 兼容模拟回答：/tool echo_time {}')

  const last = await (await request.get(`${MOCK}/__last`)).json()
  const systemMsg = (last.body.messages ?? []).find((m: { role: string }) => m.role === 'system')
  expect(systemMsg?.content).toContain('[MCP 工具返回 (echo_time)]')
  expect(systemMsg?.content).toContain('mock-mcp-result:ok')
})

test('local model discovery button runs cleanly in API settings', async ({ page }) => {
  await seed(page)
  await page.goto('/')
  await openSettings(page)
  const dialog = page.getByRole('dialog', { name: '设置' })
  if ((page.viewportSize()?.width ?? 1280) < 768) {
    await dialog.getByRole('button', { name: /模型与 API 管理/ }).click()
  } else {
    await dialog.getByRole('tab', { name: /模型与 API/ }).click()
  }
  const btn = dialog.getByRole('button', { name: '探测本机模型' })
  await expect(btn).toBeVisible()
  await btn.click()
  await expect(btn).toBeEnabled({ timeout: 5000 })
})

test('native bridge openPrompt pre-fills composer draft cleanly', async ({ page }) => {
  await seed(page, { iosShell: true })
  await page.goto('/')
  await expect(page.locator('textarea').first()).toBeVisible()
  await page.evaluate(() => {
    const win = window as unknown as { __chatDemoNativeBridge?: { openPrompt?: (s: string) => void } }
    win.__chatDemoNativeBridge?.openPrompt?.('来自快捷指令的问题')
  })
  await expect(page.locator('textarea').first()).toHaveValue('来自快捷指令的问题')
})
