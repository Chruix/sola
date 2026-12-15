export type LocalDiscoveredProvider = {
  id: 'ollama' | 'lmstudio'
  name: string
  origin: string
  models: string[]
}

const isRecord = (value: unknown): value is Record<string, unknown> =>
  typeof value === 'object' && value !== null

export const parseOllamaTags = (body: unknown): string[] => {
  if (!isRecord(body) || !Array.isArray(body.models)) {
    return []
  }
  const names = body.models.map((item) => {
    if (!isRecord(item)) {
      return ''
    }
    return typeof item.name === 'string'
      ? item.name.trim()
      : typeof item.model === 'string'
        ? item.model.trim()
        : ''
  })
  return [...new Set(names.filter(Boolean))]
}

export const parseOpenAIModels = (body: unknown): string[] => {
  const list = Array.isArray(body)
    ? body
    : isRecord(body) && Array.isArray(body.data)
      ? body.data
      : isRecord(body) && Array.isArray(body.models)
        ? body.models
        : []
  const ids = list.map((item) =>
    isRecord(item) && typeof item.id === 'string' ? item.id.trim() : ''
  )
  return [...new Set(ids.filter(Boolean))]
}

const fetchWithTimeout = async (url: string, timeoutMs: number, outerSignal?: AbortSignal) => {
  const controller = new AbortController()
  const onAbort = () => controller.abort(outerSignal?.reason)
  outerSignal?.addEventListener('abort', onAbort, { once: true })
  const timer = setTimeout(() => controller.abort(), timeoutMs)
  try {
    return await fetch(url, { method: 'GET', signal: controller.signal })
  } finally {
    clearTimeout(timer)
    outerSignal?.removeEventListener('abort', onAbort)
  }
}

/** 探测本机运行的 Ollama (11434) 与 LM Studio (1234) 服务并读取真实已装载模型。 */
export const discoverLocalProviders = async (
  timeoutMs = 1500,
  signal?: AbortSignal
): Promise<LocalDiscoveredProvider[]> => {
  const [ollamaRes, lmRes] = await Promise.allSettled([
    (async (): Promise<LocalDiscoveredProvider | null> => {
      const response = await fetchWithTimeout('http://127.0.0.1:11434/api/tags', timeoutMs, signal)
      if (!response.ok) {
        return null
      }
      const models = parseOllamaTags(await response.json())
      return models.length > 0
        ? { id: 'ollama', name: 'Ollama（本地）', origin: 'http://127.0.0.1:11434/v1', models }
        : null
    })(),
    (async (): Promise<LocalDiscoveredProvider | null> => {
      const response = await fetchWithTimeout('http://127.0.0.1:1234/v1/models', timeoutMs, signal)
      if (!response.ok) {
        return null
      }
      const models = parseOpenAIModels(await response.json())
      return models.length > 0
        ? { id: 'lmstudio', name: 'LM Studio（本地）', origin: 'http://127.0.0.1:1234/v1', models }
        : null
    })(),
  ])
  const out: LocalDiscoveredProvider[] = []
  if (ollamaRes.status === 'fulfilled' && ollamaRes.value) {
    out.push(ollamaRes.value)
  }
  if (lmRes.status === 'fulfilled' && lmRes.value) {
    out.push(lmRes.value)
  }
  return out
}
