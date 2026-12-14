import { defineConfig } from '@playwright/test'

export default defineConfig({
  testDir: './tests/e2e',
  timeout: 30_000,
  fullyParallel: false,
  workers: 1,
  reporter: [['list'], ['html', { outputFolder: 'build/playwright-report', open: 'never' }]],
  outputDir: 'build/playwright-results',
  use: {
    baseURL: 'http://127.0.0.1:4173',
    screenshot: 'only-on-failure',
    trace: 'retain-on-failure',
    channel: process.env.PW_CHANNEL || undefined,
  },
  webServer: [
    { command: 'node scripts/serve-dist.mjs 4173', url: 'http://127.0.0.1:4173', reuseExistingServer: true, timeout: 30_000 },
    { command: 'node tests/e2e/mock-server.mjs', url: 'http://127.0.0.1:18081/health', reuseExistingServer: true, timeout: 30_000 },
  ],
  projects: [
    { name: 'desktop-light', use: { browserName: 'chromium', viewport: { width: 1280, height: 800 }, colorScheme: 'light', locale: 'zh-CN' } },
    { name: 'mobile-light', use: { browserName: 'chromium', viewport: { width: 390, height: 844 }, isMobile: true, hasTouch: true, deviceScaleFactor: 3, colorScheme: 'light', locale: 'zh-CN' } },
    { name: 'mobile-dark', use: { browserName: 'chromium', viewport: { width: 390, height: 844 }, isMobile: true, hasTouch: true, deviceScaleFactor: 3, colorScheme: 'dark', locale: 'zh-CN' } },
  ],
})