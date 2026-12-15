import { createId } from '../utils/id.js'

/** 一条可复用的自定义系统提示词 */
export type SystemPromptPreset = {
  id: string
  name: string
  content: string
  updatedAt: number
}

/** 提示词模板支持的变量名（写法为 {{name}}） */
export const SYSTEM_PROMPT_VARIABLES = ['date', 'time', 'model'] as const

const VARIABLE_PATTERN = /\{\{\s*(date|time|model)\s*\}\}/g

const pad = (value: number): string => String(value).padStart(2, '0')

export type SystemPromptContext = { now?: Date; model?: string }

/**
 * 解析系统提示词中的 {{date}}（YYYY-MM-DD）、{{time}}（HH:mm）与 {{model}}（当前模型 ID）。
 * 未知变量和未提供的 model 保持原样，避免误伤普通文本。
 */
export const resolveSystemPrompt = (
  template: string,
  context: SystemPromptContext = {}
): string => {
  const now = context.now ?? new Date()
  const model = context.model ?? ''
  return template.replace(VARIABLE_PATTERN, (match, name: string) => {
    if (name === 'date') {
      return `${now.getFullYear()}-${pad(now.getMonth() + 1)}-${pad(now.getDate())}`
    }
    if (name === 'time') {
      return `${pad(now.getHours())}:${pad(now.getMinutes())}`
    }
    if (name === 'model') {
      return model || match
    }
    return match
  })
}

/** 规范化 localStorage 里的提示词库；丢弃没有名称或内容的垃圾条目，修复缺失 id。 */
export const normalizeSystemPromptPresets = (value: unknown): SystemPromptPreset[] => {
  if (!Array.isArray(value)) {
    return []
  }
  const seen = new Set<string>()
  const result: SystemPromptPreset[] = []
  for (const raw of value) {
    if (typeof raw !== 'object' || raw === null) {
      continue
    }
    const record = raw as Record<string, unknown>
    const name = typeof record.name === 'string' ? record.name.trim() : ''
    const content = typeof record.content === 'string' ? record.content : ''
    if (!name || !content.trim()) {
      continue
    }
    const candidateId = typeof record.id === 'string' ? record.id : ''
    let id = candidateId && !seen.has(candidateId) ? candidateId : createId()
    while (seen.has(id)) {
      id = createId()
    }
    seen.add(id)
    result.push({
      id,
      name,
      content,
      updatedAt:
        typeof record.updatedAt === 'number' && Number.isFinite(record.updatedAt)
          ? record.updatedAt
          : Date.now(),
    })
  }
  return result
}
