import { defineConfig } from '@playwright/test'

/**
 * WebKit（Safari 内核）回归入口：本机没有 Xcode 时，用与 iOS WKWebView 同族的 WebKit 引擎
 * 覆盖 app.spec 与 interaction-regression 的移动端用例（不含依赖 Chromium 专属截图的 ui-audit）。
 * 首次使用：node node_modules/@playwright/test/cli.js install webkit
 */
export default defineConfig({
  testDir: './tests/e2e',
  testMatch: /(app|interaction-regression)\.spec\.ts/,
  timeout: 30_000,
  fullyParallel: false,
  workers: 1,
  outputDir: 'build/playwright-results-webkit',
  use: { baseURL: 'http://127.0.0.1:4173', screenshot: 'only-on-failure', trace: 'retain-on-failure' },
  webServer: [
    { command: 'node scripts/serve-dist.mjs 4173', url: 'http://127.0.0.1:4173', reuseExistingServer: true, timeout: 30_000 },
    { command: 'node tests/e2e/mock-server.mjs', url: 'http://127.0.0.1:18081/health', reuseExistingServer: true, timeout: 30_000 },
  ],
  projects: [
    { name: 'webkit-mobile-light', use: { browserName: 'webkit', viewport: { width: 390, height: 844 }, isMobile: true, hasTouch: true, deviceScaleFactor: 3, colorScheme: 'light', locale: 'zh-CN' } },
    { name: 'webkit-mobile-dark', use: { browserName: 'webkit', viewport: { width: 390, height: 844 }, isMobile: true, hasTouch: true, deviceScaleFactor: 3, colorScheme: 'dark', locale: 'zh-CN' } },
  ],
})
