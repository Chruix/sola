#!/usr/bin/env node
/** 跨平台构建：清空 dist 后设置 NODE_ENV=production 调 rspack（原 rm -rf 写法在 Windows 上不可用）。 */
import { rmSync } from 'node:fs'
import { spawnSync } from 'node:child_process'
import { fileURLToPath } from 'node:url'
import { dirname, join } from 'node:path'

const root = dirname(dirname(fileURLToPath(import.meta.url)))
rmSync(join(root, 'dist'), { recursive: true, force: true })

const result = spawnSync(
  process.platform === 'win32' ? 'pnpm.cmd' : 'pnpm',
  ['exec', 'rspack', 'build', '-c', 'rspack.config.ts'],
  { cwd: root, stdio: 'inherit', env: { ...process.env, NODE_ENV: 'production' }, shell: process.platform === 'win32' }
)
process.exit(result.status ?? 1)
