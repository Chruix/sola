import { ApiError, isErrorBody, readErrorResponse, request } from './http.js'
import { resizeUploadImage } from '../../utils/resizeUploadImage.js'
import { getActiveApiConfig, getApiOrigin, type ApiConfig } from '../settings.js'
import { readMessageEvent } from './parseEvent.js'
import { readServerSentEvents } from './sse.js'
import { apiModelsUrl, type ApiProtocol } from './protocols.js'
import { streamAnthropicMessage } from './anthropic.js'
import { streamOpenAIMessage } from './openai.js'
import { streamGeminiMessage } from './gemini.js'
import type {
  CreateMessageRequest,
  FileObject,
  FilePurpose,
  MessageStreamEvent,
} from './types.js'

/** Anthropic 兼容接口的前缀；API 地址可在设置中自定义，请求时再拼接 */
const anthropicBaseUrl = () => `${getApiOrigin()}/anthropic/v1`
/** 引用 Files API 上传的图片、调用 Anthropic 兼容 Files API 时必须携带 */
const FILES_BETA = 'files-api-2025-04-14'

export { ApiError, request } from './http.js'
export type { ApiErrorKind } from './http.js'
const anthropicHeaders = (apiKey: string, beta: boolean): Record<string, string> => ({
  // DeepSeek 兼容接口的鉴权方式，也可使用 Authorization: Bearer。
  'x-api-key': apiKey,
  // Files API 和通过 file_id 引用图片时必传；纯文本聊天无需携带。
  ...(beta ? { 'anthropic-beta': FILES_BETA } : {}),
})

/** 各协议获取模型列表 / 测试连接使用的请求头。Anthropic 用 x-api-key + 版本头，其余用 Bearer。 */
export const modelListHeaders = (apiKey: string, protocol: ApiProtocol): Record<string, string> => {
  if (protocol === 'anthropic') {
    return {
      'x-api-key': apiKey,
      'anthropic-version': '2023-06-01',
      'anthropic-dangerous-direct-browser-access': 'true',
    }
  }
  if (protocol === 'google') {
    return apiKey ? { 'x-goog-api-key': apiKey } : {}
  }
  return apiKey ? { Authorization: `Bearer ${apiKey}` } : {}
}

/** 用 GET /models 校验 API Key（不产生费用）；可指定地址和协议用于保存前测试自定义 API */
export const verifyApiKey = async (
  apiKey: string,
  signal?: AbortSignal,
  origin = getApiOrigin(),
  protocol: ApiProtocol = 'deepseek'
): Promise<void> => {
  await request(apiModelsUrl(protocol, origin), {
    method: 'GET',
    headers: modelListHeaders(apiKey, protocol),
    signal,
  })
}

const isRecord = (value: unknown): value is Record<string, unknown> =>
  typeof value === 'object' && value !== null

/** 兼容 OpenAI/DeepSeek 常见的模型列表结构（data/models/直接数组），提取去重后的模型 ID */
const readModelIds = (body: unknown): string[] => {
  const list = Array.isArray(body)
    ? body
    : isRecord(body) && Array.isArray(body.data)
      ? body.data
      : isRecord(body) && Array.isArray(body.models)
        ? body.models
        : []
  const ids = list.map((item) => {
    if (typeof item === 'string') {
      return item
    }
    if (!isRecord(item)) {
      return ''
    }
    return typeof item.id === 'string'
      ? item.id
      : typeof item.name === 'string'
        ? item.name
        : ''
  })
  return [...new Set(ids.map((id) => id.trim()).filter(Boolean))]
}

/** 获取服务端提供的可用模型；与 verifyApiKey 共用 GET /models，不产生生成费用 */
export const fetchApiModels = async (
  apiKey: string,
  signal?: AbortSignal,
  origin = getApiOrigin(),
  protocol: ApiProtocol = 'deepseek'
): Promise<string[]> => {
  const response = await request(apiModelsUrl(protocol, origin), {
    method: 'GET',
    headers: modelListHeaders(apiKey, protocol),
    signal,
  })
  let body: unknown = null
  try {
    body = await response.json()
  } catch {
    // 非 JSON 响应按“没有可用模型”处理，提示用户手动填写
  }
  const models = readModelIds(body)
  if (models.length === 0) {
    throw new ApiError('protocol', { key: 'apiConfigModelsEmpty' })
  }
  return models
}

/**
 * POST /anthropic/v1/files 上传附件（不设过期时间，会话里的历史附件一直可用）。
 * purpose 为 null 时不传该字段（图片）；purpose 必须排在 file 之前。
 */
export const uploadFile = async (
  apiKey: string,
  file: File,
  purpose: FilePurpose | null,
  signal?: AbortSignal
): Promise<FileObject> => {
  const form = new FormData()
  if (purpose) {
    form.append('purpose', purpose)
  }
  form.append('file', purpose === null ? await resizeUploadImage(file, signal) : file)
  const response = await request(`${anthropicBaseUrl()}/files`, {
    method: 'POST',
    headers: anthropicHeaders(apiKey, true),
    body: form,
    signal,
  })
  return (await response.json()) as FileObject
}

/** DELETE /anthropic/v1/files/{file_id} */
export const deleteFile = async (apiKey: string, fileId: string): Promise<void> => {
  await request(`${anthropicBaseUrl()}/files/${encodeURIComponent(fileId)}`, {
    method: 'DELETE',
    headers: anthropicHeaders(apiKey, true),
  })
}

const hasFile = (body: CreateMessageRequest) =>
  body.messages.some(
    (message) =>
      typeof message.content !== 'string' &&
      message.content.some((block) => block.type === 'image' || block.type === 'document')
  )

/**
 * POST /anthropic/v1/messages（stream: true），逐个产出流式事件，收到 message_stop 时结束。
 * ping、保活注释与无法解析的内容不产出；中止请求时抛出 signal 的 AbortError。
 */
export async function* streamMessage(
  apiKey: string,
  body: CreateMessageRequest,
  signal: AbortSignal,
  origin = getApiOrigin()
): AsyncGenerator<MessageStreamEvent> {
  const response = await request(`${origin}/anthropic/v1/messages`, {
    method: 'POST',
    headers: {
      ...anthropicHeaders(apiKey, hasFile(body)),
      'Content-Type': 'application/json',
      Accept: 'text/event-stream',
    },
    body: JSON.stringify({ ...body, reasoning_effort: undefined, stream: true }),
    signal,
  })
  const contentType = response.headers.get('Content-Type') ?? ''
  if (!response.body || !contentType.includes('text/event-stream')) {
    throw await readErrorResponse(response, 'protocol', '')
  }
  for await (const { event: eventName, data } of readServerSentEvents(response.body, signal)) {
    let payload: unknown
    try {
      payload = JSON.parse(data)
    } catch {
      if (eventName !== 'error') {
        continue
      }
    }
    if (isErrorBody(payload)) {
      throw new ApiError('stream', payload.error.message)
    }
    if (eventName === 'error') {
      throw new ApiError('stream', data)
    }
    const event = readMessageEvent(payload)
    if (!event) {
      continue
    }
    yield event
    if (event.type === 'message_stop') {
      return
    }
  }
  // 服务端没有提供错误内容时保持为空，不推测断流原因。
  throw new ApiError('interrupted', '')
}

/**
 * 统一入口：按指定或当前 API 配置声明的协议分派到对应适配器，上层拿到的永远是同一套 MessageStreamEvent。
 * 适配器只依赖 http.ts，不依赖本文件，避免循环依赖。
 */
export async function* streamChatMessage(
  apiKey: string,
  body: CreateMessageRequest,
  signal: AbortSignal,
  configOverride?: ApiConfig
): AsyncGenerator<MessageStreamEvent> {
  const config = configOverride ?? getActiveApiConfig()
  if (config.protocol === 'openai') {
    yield* streamOpenAIMessage(apiKey, body, signal, config.origin)
    return
  }
  if (config.protocol === 'anthropic') {
    yield* streamAnthropicMessage(apiKey, body, signal, config.origin)
    return
  }
  if (config.protocol === 'google') {
    yield* streamGeminiMessage(apiKey, body, signal, config.origin)
    return
  }
  yield* streamMessage(apiKey, body, signal, config.origin)
}