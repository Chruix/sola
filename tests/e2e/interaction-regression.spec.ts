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
  await page.getByRole('button', { name: '开始语音对话' }).click()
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

test('model & reasoning effort sheet switches effort steps and models', async ({ page }) => {
  await openMobile(page)
  await page.getByRole('button', { name: '模型与思考' }).click()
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
  await expect(page.getByRole('button', { name: '模型与思考' })).toContainText('o3-mini')
  await expect(page.getByRole('button', { name: '模型与思考' })).toContainText('高')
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
