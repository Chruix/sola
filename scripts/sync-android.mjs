import { cpSync, existsSync, mkdirSync, rmSync } from 'node:fs'
import { resolve } from 'node:path'

const root = resolve(import.meta.dirname, '..')
const source = resolve(root, 'dist')
const target = resolve(root, 'android/app/src/main/assets/www')

if (!existsSync(resolve(source, 'index.html'))) {
  console.error('dist/index.html not found. Run `pnpm build` first.')
  process.exit(1)
}

rmSync(target, { recursive: true, force: true })
mkdirSync(target, { recursive: true })
cpSync(source, target, { recursive: true })
console.log(`Synced ${source} -> ${target}`)
