import { expect, test, type Page } from '@playwright/test'

const OPENAI = {
  id: 'ui-motion-openai', name: 'Motion OpenAI', protocol: 'openai',
  origin: 'http://127.0.0.1:18081/v1', apiKey: 'sk-motion', models: ['mock-gpt', 'o3-mini'], model: 'mock-gpt',
}

const openMobile = async (page: Page) => {
  await page.setViewportSize({ width: 390, height: 844 })
  await page.addInitScript((config) => {
    localStorage.setItem('chat-demo:api-configs', JSON.stringify([config]))
    localStorage.setItem('chat-demo:active-api-id', config.id)
  }, OPENAI)
  await page.goto('/')
  await page.getByText('欢迎回来，想从哪里开始？').waitFor()
  await page.waitForTimeout(450)
}

test('mobile drawer uses the 380ms push transition instead of snapping', async ({ page }) => {
  await openMobile(page)
  const transition = await page.locator('main').evaluate((el) => getComputedStyle(el).transitionDuration)
  expect(transition).toContain('0.38s')

  const samples = await page.evaluate(async () => {
    const main = document.querySelector('main')!
    const button = document.querySelector<HTMLButtonElement>('[aria-label="打开边栏"]')!
    const out: { t: number; transform: string }[] = []
    const start = performance.now()
    button.click()
    await new Promise<void>((resolve) => {
      const tick = () => {
        out.push({ t: performance.now() - start, transform: getComputedStyle(main).transform })
        if (performance.now() - start < 520) requestAnimationFrame(tick)
        else resolve()
      }
      requestAnimationFrame(tick)
    })
    return out
  })
  expect(samples.length).toBeGreaterThan(3)
  expect(samples.some((s) => s.transform !== 'none' && !s.transform.includes('310'))).toBe(true)
  await page.waitForTimeout(350)
  expect(await page.locator('main').evaluate((el) => getComputedStyle(el).transform)).toMatch(
    /matrix\(1, 0, 0, 1, 310, 0\)/
  )
})

test('settings pages and overlays animate on enter', async ({ page }) => {
  await openMobile(page)
  await page.getByRole('button', { name: '打开边栏' }).click()
  await page.waitForTimeout(420)
  await page.getByRole('button', { name: '设置' }).click()
  const dialog = page.getByRole('dialog', { name: '设置' })
  await dialog.waitFor()
  const sheet = dialog.locator('div').first()
  expect(await sheet.evaluate((el) => getComputedStyle(el).animationName)).not.toBe('none')
  await page.waitForTimeout(400)
  await page.getByRole('button', { name: /外观/ }).click()
  const pageContent = dialog.locator('[class*="pageContent"]').first()
  expect(await pageContent.evaluate((el) => getComputedStyle(el).animationName)).not.toBe('none')
  await page.getByRole('button', { name: '返回' }).click()
  await page.waitForTimeout(300)
  await page.getByRole('button', { name: '关闭' }).click()
  await page.waitForTimeout(400)

  await page.locator('textarea').first().fill('motion menu')
  await page.locator('textarea').first().press('Enter')
  await page.getByText('这是 OpenAI 兼容模拟回答：', { exact: false }).waitFor({ timeout: 15_000 })
  await page.getByRole('button', { name: '打开边栏' }).click()
  await page.waitForTimeout(420)
  await page.getByRole('button', { name: '更多' }).first().click()
  const menu = page.getByRole('menu')
  await menu.waitFor()
  expect(await menu.evaluate((el) => getComputedStyle(el).animationName)).not.toBe('none')
  await page.getByRole('menuitem', { name: '删除' }).click()
  await page.waitForTimeout(100)
  const modal = page.getByRole('dialog').last()
  expect(await modal.evaluate((el) => getComputedStyle(el).animationName)).not.toBe('none')
})

test('tapping composer buttons while textarea is focused is not swallowed by blur-collapse', async ({ page }) => {
  await openMobile(page)
  await page.locator('textarea').first().fill('tap send')
  await page.locator('textarea').first().press('Enter')
  await page.getByText('这是 OpenAI 兼容模拟回答：tap send', { exact: false }).waitFor({ timeout: 15_000 })
  await page.waitForTimeout(400)

  await page.locator('textarea').first().click()
  await page.waitForTimeout(150)
  await page.getByRole('button', { name: '上传文件' }).click()
  await expect(page.getByRole('dialog', { name: '上传文件' })).toBeVisible()
})

test('voice controls enter immersive voice dock and return cleanly', async ({ page }) => {
  await openMobile(page)
  await expect(page.getByRole('button', { name: '无痕对话' })).toBeVisible()
  await expect(page.getByRole('button', { name: '开始语音对话' })).toHaveCount(0)

  await page.getByRole('button', { name: '开始语音', exact: true }).click()
  await expect(page.getByRole('button', { name: '语音设置' })).toBeVisible()
  await expect(page.getByRole('button', { name: '按住说话' })).toBeVisible()
  await page.getByRole('button', { name: '切换至键盘' }).click()
  await expect(page.locator('textarea').first()).toBeVisible()

  await page.getByRole('button', { name: '开始语音', exact: true }).click()
  await expect(page.getByRole('button', { name: '按住说话' })).toBeVisible()
  await page.getByRole('button', { name: '有问题，随便问' }).click()
  await expect(page.locator('textarea').first()).toBeVisible()
})

test('mobile drawer and add API modal have zero horizontal overflow or left clipping', async ({ page }) => {
  await openMobile(page)
  await page.locator('textarea').first().fill('检查左侧裁切')
  await page.locator('textarea').first().press('Enter')
  await page.getByText('这是 OpenAI 兼容模拟回答：检查左侧裁切', { exact: false }).waitFor({ timeout: 15_000 })

  await page.getByRole('button', { name: '打开边栏' }).click()
  await page.waitForTimeout(420)
  const drawerMetrics = await page.evaluate(() => {
    const drawer = document.querySelector<HTMLElement>('[data-mobile-drawer]')!
    const list = drawer.querySelector<HTMLElement>('[class*="list"]')!
    const item = drawer.querySelector<HTMLElement>('[class*="item"]')!
    const dRect = drawer.getBoundingClientRect()
    const iRect = item.getBoundingClientRect()
    return {
      listOverflow: list.scrollWidth - list.clientWidth,
      leftInset: iRect.left - dRect.left,
    }
  })
  expect(drawerMetrics.listOverflow).toBeLessThanOrEqual(1)
  expect(drawerMetrics.leftInset).toBeGreaterThanOrEqual(8)

  await page.getByRole('button', { name: '设置' }).click()
  const settingsDialog = page.getByRole('dialog', { name: '设置' })
  await settingsDialog.waitFor()
  await page.getByRole('button', { name: /模型与 API/ }).click()
  await page.getByRole('button', { name: '添加 API' }).click()
  const addDialog = page.getByRole('dialog', { name: '添加 API' })
  await addDialog.waitFor()
  const modalMetrics = await addDialog.evaluate((el) => {
    const main = el.querySelector<HTMLElement>('[class*="main"]')!
    const select = el.querySelector<HTMLElement>('select')!
    const dRect = el.getBoundingClientRect()
    const sRect = select.getBoundingClientRect()
    return {
      mainOverflow: main.scrollWidth - main.clientWidth,
      selectLeftInset: sRect.left - dRect.left,
    }
  })
  expect(modalMetrics.mainOverflow).toBeLessThanOrEqual(1)
  expect(modalMetrics.selectLeftInset).toBeGreaterThanOrEqual(12)
})

test('model & reasoning effort sheet switches effort steps and models via ThinkingGauge', async ({ page }) => {
  await openMobile(page)
  await expect(page.locator('[class*="mobileModelPill"]')).toHaveCount(0)
  const gauge = page.getByRole('button', { name: '模型与思考' })
  await expect(gauge).toBeVisible()
  await gauge.click()
  const sheet = page.getByRole('dialog', { name: '模型与思考' })
  await sheet.waitFor()
  await sheet.getByRole('button', { name: /mock-gpt/ }).first().click()
  const listbox = sheet.getByRole('listbox', { name: '模型' })
  await listbox.waitFor()
  await listbox.getByRole('option', { name: 'o3-mini' }).click()
  await expect(sheet.getByRole('radiogroup', { name: '思考强度' })).toBeVisible()
  await sheet.getByRole('radio', { name: '高' }).click()
  await expect(sheet.getByRole('radio', { name: '高' })).toHaveAttribute('aria-checked', 'true')
  await sheet.getByRole('button', { name: '关闭' }).first().click()
  await expect(gauge).toHaveAttribute('data-model', 'o3-mini')
  await expect(gauge).toHaveAttribute('data-effort', 'high')
})

test('hidden native top bar releases its 46px safe-area reservation', async ({ page }) => {
  await openMobile(page)
  await page.evaluate(() => {
    document.documentElement.dataset.nativeShell = 'ios'
  })
  await expect
    .poll(() =>
      page.evaluate(() => getComputedStyle(document.documentElement).getPropertyValue('--native-top-extra').trim())
    )
    .toBe('46px')
  await page.evaluate(() => {
    document.documentElement.dataset.nativeTopVisible = 'false'
  })
  await expect
    .poll(() =>
      page.evaluate(() => getComputedStyle(document.documentElement).getPropertyValue('--native-top-extra').trim())
    )
    .toBe('0px')
})

test('fresh boot without API key does not auto-open settings and persists key even when native secure bridge fails', async ({ page }) => {
  await page.setViewportSize({ width: 390, height: 844 })
  await page.addInitScript(() => {
    ;(window as unknown as { __chatDemoSecureStorage?: unknown }).__chatDemoSecureStorage = {
      get: () => '',
      set: () => false,
    }
  })
  await page.goto('/')
  await page.getByText('欢迎回来，想从哪里开始？').waitFor()
  await page.waitForTimeout(350)
  await expect(page.getByRole('dialog', { name: '设置' })).toHaveCount(0)

  // 无 API Key 时点「+」依然能打开附件/工具面板，不会被直接跳到配置页
  await page.getByRole('button', { name: '上传文件' }).click()
  const attSheet = page.getByRole('dialog', { name: '上传文件' })
  await expect(attSheet).toBeVisible()
  await expect(page.getByRole('dialog', { name: '设置' })).toHaveCount(0)
  await page.keyboard.press('Escape')
  await expect(attSheet).toHaveCount(0)

  await page.getByRole('button', { name: '打开边栏' }).click()
  await page.waitForTimeout(420)
  await page.getByRole('button', { name: '设置' }).click()
  const settingsDialog = page.getByRole('dialog', { name: '设置' })
  await settingsDialog.waitFor()
  await page.getByRole('button', { name: /模型与 API/ }).click()
  await expect(page.getByRole('dialog', { name: '编辑 API' })).toHaveCount(0)

  await page.getByRole('button', { name: '编辑' }).first().click()
  const editor = page.getByRole('dialog', { name: '编辑 API' })
  await editor.waitFor()
  await editor.getByPlaceholder('请输入 API Key').fill('sk-persisted-key')
  await editor.getByRole('button', { name: '确定' }).click()
  await expect(editor).toHaveCount(0)

  await page.reload()
  await page.getByText('欢迎回来，想从哪里开始？').waitFor()
  const persisted = await page.evaluate(() => {
    const raw = localStorage.getItem('chat-demo:api-configs')
    const parsed = raw ? (JSON.parse(raw) as { apiKey?: string }[]) : []
    return parsed[0]?.apiKey ?? ''
  })
  expect(persisted).toBe('sk-persisted-key')
})

test('message and session menus stay within viewport bounds without clipping', async ({ page }) => {
  await page.setViewportSize({ width: 390, height: 844 })
  await page.addInitScript((config) => {
    localStorage.setItem('chat-demo:api-configs', JSON.stringify([config]))
    localStorage.setItem('chat-demo:active-api-id', config.id)
  }, OPENAI)
  await page.goto('/')
  await page.locator('textarea').first().fill('检查菜单边界定位')
  await page.locator('textarea').first().press('Enter')
  await page.getByText('这是 OpenAI 兼容模拟回答：检查菜单边界定位', { exact: false }).waitFor({ timeout: 15_000 })

  // 助手消息「更多」菜单在窄屏下不能向左溢出裁切
  await page.locator('main').getByRole('button', { name: '更多' }).last().click()
  const assistantMenu = page.getByRole('menu')
  await assistantMenu.waitFor()
  await page.waitForTimeout(260)
  const aBox = await assistantMenu.boundingBox()
  expect(aBox).not.toBeNull()
  expect(aBox!.x).toBeGreaterThanOrEqual(8)
  expect(aBox!.x + aBox!.width).toBeLessThanOrEqual(390 - 8)
  expect(aBox!.y).toBeGreaterThanOrEqual(8)
  expect(aBox!.y + aBox!.height).toBeLessThanOrEqual(844 - 8)
  await page.keyboard.press('Escape')
  await expect(assistantMenu).toHaveCount(0)

  // 抽屉会话「更多」菜单不能向右溢出裁切
  await page.getByRole('button', { name: '打开边栏' }).click()
  await page.waitForTimeout(420)
  await page.locator('[data-mobile-drawer]').getByRole('button', { name: '更多' }).first().click()
  const sessionMenu = page.getByRole('menu')
  await sessionMenu.waitFor()
  await page.waitForTimeout(260)
  const sBox = await sessionMenu.boundingBox()
  expect(sBox).not.toBeNull()
  expect(sBox!.x).toBeGreaterThanOrEqual(8)
  expect(sBox!.x + sBox!.width).toBeLessThanOrEqual(390 - 8)
  expect(sBox!.y).toBeGreaterThanOrEqual(8)
  expect(sBox!.y + sBox!.height).toBeLessThanOrEqual(844 - 8)
})

test('AttachmentSheet hides checkmarks when off, 375px composer fits cleanly, and personalization button does not crush', async ({ page }) => {
  await page.setViewportSize({ width: 375, height: 667 })
  await page.addInitScript(() => {
    const config = {
      id: 'ui-narrow-deepseek',
      name: 'Narrow DeepSeek',
      protocol: 'deepseek',
      origin: 'https://api.deepseek.com',
      apiKey: 'sk-narrow',
      models: ['deepseek-flash-long-model-name-check', 'deepseek-v4-pro'],
      model: 'deepseek-flash-long-model-name-check',
    }
    localStorage.setItem('chat-demo:api-configs', JSON.stringify([config]))
    localStorage.setItem('chat-demo:active-api-id', config.id)
  })
  await page.goto('/')
  await page.getByText('欢迎回来，想从哪里开始？').waitFor()
  await page.waitForTimeout(350)

  const rowOverflow = await page.evaluate(() => {
    const row = document.querySelector<HTMLElement>('[class*="functionRow"]')
    return row ? row.scrollWidth - row.clientWidth : 999
  })
  expect(rowOverflow).toBeLessThanOrEqual(1)

  await page.getByRole('button', { name: '上传文件' }).click()
  const sheet = page.getByRole('dialog', { name: '上传文件' })
  await sheet.waitFor()
  await expect(sheet.getByRole('button', { name: '深度思考' })).toHaveAttribute('aria-pressed', 'false')
  await expect(sheet.getByRole('button', { name: '智能搜索' })).toHaveAttribute('aria-pressed', 'false')
  await expect(sheet.locator('[class*="optionCheck"]')).toHaveCount(0)

  await sheet.getByRole('button', { name: '深度思考' }).click()
  await expect(sheet).toHaveCount(0)
  await page.getByRole('button', { name: '上传文件' }).click()
  await sheet.waitFor()
  await expect(sheet.getByRole('button', { name: '深度思考' })).toHaveAttribute('aria-pressed', 'true')
  await expect(sheet.locator('[class*="optionCheck"]')).toHaveCount(1)
  await page.keyboard.press('Escape')
  await expect(sheet).toHaveCount(0)

  await page.getByRole('button', { name: '打开边栏' }).click()
  await page.waitForTimeout(420)
  await page.getByRole('button', { name: '设置' }).click()
  const settingsDialog = page.getByRole('dialog', { name: '设置' })
  await settingsDialog.waitFor()
  await page.getByRole('button', { name: /个性化/ }).click()
  const newPromptBtn = settingsDialog.getByRole('button', { name: '新建提示词' })
  await expect(newPromptBtn).toBeVisible()
  const btnMetrics = await newPromptBtn.evaluate((el) => {
    const rect = el.getBoundingClientRect()
    return { overflow: el.scrollWidth - el.clientWidth, width: rect.width, height: rect.height }
  })
  expect(btnMetrics.overflow).toBeLessThanOrEqual(1)
  expect(btnMetrics.width).toBeGreaterThanOrEqual(80)
  expect(btnMetrics.height).toBeGreaterThanOrEqual(32)
})

test('mobile single-row composer stays single-row on focus, shows removable search chip, swipe drawer works, and VoiceOrb renders HD', async ({ browser }) => {
  const context = await browser.newContext({
    viewport: { width: 390, height: 844 },
    deviceScaleFactor: 3,
    isMobile: true,
    hasTouch: true,
  })
  const page = await context.newPage()
  await page.addInitScript(() => {
    const config = {
      id: 'ui-ds-b9',
      name: 'DeepSeek',
      protocol: 'deepseek',
      origin: 'https://api.deepseek.com',
      apiKey: 'sk-b9',
      models: ['deepseek-flash'],
      model: 'deepseek-flash',
    }
    localStorage.setItem('chat-demo:api-configs', JSON.stringify([config]))
    localStorage.setItem('chat-demo:active-api-id', config.id)
  })
  await page.goto('/')
  await page.getByText('欢迎回来，想从哪里开始？').waitFor()
  await page.waitForTimeout(350)

  // VoiceOrb 使用 Retina 分辨率且不套用 blur 滤镜
  const orbMetrics = await page.evaluate(() => {
    const canvas = document.querySelector<HTMLCanvasElement>('[class*="orb"] canvas')!
    return {
      width: canvas.width,
      height: canvas.height,
      filter: getComputedStyle(canvas).filter,
    }
  })
  expect(orbMetrics.width).toBeGreaterThanOrEqual(240)
  expect(orbMetrics.height).toBeGreaterThanOrEqual(240)
  expect(orbMetrics.filter).toBe('none')

  // 移动端输入胶囊默认单行、聚焦不跳行
  const wrapper = page.locator('[class*="host"] [class*="wrapper"]').first()
  const idleBox = await wrapper.boundingBox()
  expect(idleBox).not.toBeNull()
  expect(idleBox!.height).toBeLessThanOrEqual(64)
  await page.locator('textarea').first().focus()
  await page.waitForTimeout(150)
  const focusedBox = await wrapper.boundingBox()
  expect(focusedBox!.height).toBeLessThanOrEqual(64)

  // 开启联网搜索后出现可移除 Chip，点关闭移除并恢复单行
  await page.getByRole('button', { name: '上传文件' }).click()
  await page.getByRole('dialog', { name: '上传文件' }).getByRole('button', { name: '智能搜索' }).click()
  const searchChip = wrapper.locator('[class*="contextChip-"]').filter({ hasText: '智能搜索' })
  await expect(searchChip).toBeVisible()
  await searchChip.getByRole('button', { name: '关闭' }).click()
  await expect(searchChip).toHaveCount(0)

  // 全屏中段右滑手势打开侧边栏，左滑关闭侧边栏（兼容 WebKit 不允许 new Touch() 构造器）
  const dispatchSwipe = async (targetSelector: string, startX: number, moves: number[], y = 420) => {
    await page.evaluate(
      ({ targetSelector, startX, moves, y }) => {
        const target = document.querySelector<HTMLElement>(targetSelector)!
        const emit = (type: string, x: number, touchY: number) => {
          const ev = new Event(type, { bubbles: true, cancelable: true })
          const pt = { identifier: 1, target, clientX: x, clientY: touchY, pageX: x, pageY: touchY }
          Object.defineProperty(ev, 'touches', { value: type === 'touchend' ? [] : [pt] })
          Object.defineProperty(ev, 'changedTouches', { value: [pt] })
          target.dispatchEvent(ev)
        }
        emit('touchstart', startX, y)
        for (const x of moves) {
          emit('touchmove', x, y + 2)
        }
        emit('touchend', moves[moves.length - 1], y + 2)
      },
      { targetSelector, startX, moves, y }
    )
  }

  await dispatchSwipe('main', 180, [210, 270, 330])
  await page.waitForTimeout(420)
  expect(await page.locator('main').evaluate((el) => getComputedStyle(el).transform)).toMatch(/matrix\(1, 0, 0, 1, 310, 0\)/)

  await dispatchSwipe('[class*="drawerDismiss"]', 340, [280, 190, 90])
  await page.waitForTimeout(420)
  expect(await page.locator('main').evaluate((el) => getComputedStyle(el).transform)).toBe('none')

  await context.close()
})
