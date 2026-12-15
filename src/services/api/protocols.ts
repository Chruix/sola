/**
 * 模型服务协议：一套 API 配置除地址/Key/模型外，还要声明它说哪种协议。
 * - deepseek：DeepSeek 官方 chat-demo 的 Anthropic 兼容 Messages API（含深度思考、联网搜索、Files 上传、自动标题等扩展）
 * - openai：OpenAI Chat Completions 兼容协议（OpenAI、OpenRouter、硅基流动、Ollama、LM Studio 等）
 * - anthropic：Anthropic 官方 Messages API
 */

export type ApiProtocol = 'deepseek' | 'openai' | 'anthropic' | 'google'

export const API_PROTOCOLS: readonly ApiProtocol[] = ['deepseek', 'openai', 'anthropic', 'google']

export const DEFAULT_API_PROTOCOL: ApiProtocol = 'deepseek'

export const isApiProtocol = (value: unknown): value is ApiProtocol =>
  value === 'deepseek' || value === 'openai' || value === 'anthropic' || value === 'google'

/** 协议能力矩阵：界面与请求构造都以此为准，不向服务端发送协议没有的字段。 */
export type ApiProtocolCapabilities = {
  /** 是否支持请求级深度思考开关 */
  thinking: boolean
  /** 是否支持服务端联网搜索 */
  search: boolean
  /** 是否支持附件（Files API 上传） */
  files: boolean
  /** 是否支持服务端自动生成会话标题 */
  autoTitle: boolean
  /** 协议层是否可发送图片内容（具体模型能力仍以模型为准） */
  vision: boolean
}

export const API_PROTOCOL_CAPABILITIES: Record<ApiProtocol, ApiProtocolCapabilities> = {
  deepseek: { thinking: true, search: true, files: true, autoTitle: true, vision: true },
  openai: { thinking: false, search: false, files: false, autoTitle: false, vision: true },
  anthropic: { thinking: false, search: false, files: false, autoTitle: false, vision: true },
  google: { thinking: true, search: false, files: false, autoTitle: false, vision: true },
}

export const getProtocolCapabilities = (protocol: ApiProtocol): ApiProtocolCapabilities =>
  API_PROTOCOL_CAPABILITIES[protocol] ?? API_PROTOCOL_CAPABILITIES.deepseek

const trimOrigin = (origin: string): string => origin.replace(/\/+$/, '')

/** OpenAI 的 base URL 习惯带 /v1；用户只填主机时自动补上。 */
export const openAiApiBase = (origin: string): string => {
  const base = trimOrigin(origin)
  return /\/v1$/i.test(base) ? base : `${base}/v1`
}

/** Anthropic 的 base URL 习惯是主机 + /v1。 */
export const anthropicApiBase = (origin: string): string => {
  const base = trimOrigin(origin)
  return /\/v1$/i.test(base) ? base : `${base}/v1`
}

/** Google Gemini Generative Language API base（习惯带 /v1beta）。 */
export const googleApiBase = (origin: string): string => {
  const base = trimOrigin(origin)
  return /\/v1(beta)?$/i.test(base) ? base : `${base}/v1beta`
}

/** 各协议获取模型列表的地址（OpenAI/Anthropic 官方都有 GET /models，Ollama 也兼容）。 */
export const apiModelsUrl = (protocol: ApiProtocol, origin: string): string => {
  if (protocol === 'openai') {
    return `${openAiApiBase(origin)}/models`
  }
  if (protocol === 'anthropic') {
    return `${anthropicApiBase(origin)}/models`
  }
  if (protocol === 'google') {
    return `${googleApiBase(origin)}/models`
  }
  return `${trimOrigin(origin)}/models`
}

/** DeepSeek 官方 chat-demo 的 Anthropic 兼容接口前缀。 */
export const deepseekAnthropicBase = (origin: string): string =>
  `${trimOrigin(origin)}/anthropic/v1`