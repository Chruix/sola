import { create } from 'zustand'
import { createId } from '../utils/id.js'
import type { TtsVoice } from './api/speech.js'
import { DEFAULT_API_PROTOCOL, isApiProtocol, type ApiProtocol } from './api/protocols.js'
import { normalizeLocation, type UserLocation } from './location.js'
import { normalizeSystemPromptPresets, type SystemPromptPreset } from './systemPrompt.js'

export type Locale = 'zh-CN' | 'en-US'

export type ModelParamsSettings = {
  temperature: number | null
  maxTokens: number | null
  contextBudgetTokens: number | null
}

export type WebDavSyncSettings = {
  enabled: boolean
  endpoint: string
  username: string
  password: string
  filename: string
}

export type McpServiceSettings = {
  enabled: boolean
  endpoint: string
  apiKey: string
}

export type SearchServiceSettings = {
  provider: 'deepseek' | 'custom'
  endpoint: string
  apiKey: string
}

export type VoiceServiceKind = 'deepseek' | 'openai-compatible' | 'system'
export type VoiceServiceSettings = {
  asr: VoiceServiceKind
  tts: VoiceServiceKind
  origin: string
  apiKey: string
  asrModel: string
  ttsModel: string
  ttsVoice: string
}

/** 主题偏好；默认跟随系统 */
export type ThemePreference = 'light' | 'dark' | 'system'

/** 强调色偏好；默认极简素墨 */
export type AccentColorPreference = 'monochrome' | 'amber' | 'terracotta' | 'sage' | 'mist'

/** 思考深度（映射到 OpenAI reasoning_effort / Anthropic budget_tokens / Gemini thinkingBudget） */
export type ReasoningEffort = 'low' | 'medium' | 'high'

/** 聊天正文字号 */
export type FontSizePreference = 'standard' | 'large' | 'xlarge'

/** 聊天背景：默认、三种浅色渐变，或用户自选的图片 */
export type ChatBackgroundPreference = 'default' | 'warm' | 'mist' | 'sage' | 'image'

/** 构建期注入的默认 API 地址 */
export const DEFAULT_API_ORIGIN = (
  typeof __API_ORIGIN__ === 'string' ? __API_ORIGIN__ : 'https://api.deepseek.com'
).replace(/\/+$/, '')

/** 一套可切换的 API 配置：地址、Key 与可用模型；模型在输入框中切换 */
export type ApiConfig = {
  id: string
  /** 设置里展示的名称 */
  name: string
  /** 该配置使用的模型服务协议；旧数据没有该字段时按 deepseek 处理 */
  protocol: ApiProtocol
  /** API 根地址，不含末尾斜杠；请求时在其后拼接接口路径 */
  origin: string
  apiKey: string
  /** 该服务可用的模型 ID，至少一个 */
  models: string[]
  /** 当前选中的模型，始终属于 models */
  model: string
}

/** 新建或编辑 API 时提交的内容 */
export type ApiConfigInput = Omit<ApiConfig, 'id'>

/** 本机设置，存 localStorage：API 配置、语言、主题、位置、朗读音色、深度思考与智能搜索开关、侧边栏收起状态 */
type Settings = {
  apiConfigs: ApiConfig[]
  /** 当前使用的 API 配置 */
  activeApiId: string
  locale: Locale
  themePreference: ThemePreference
  accentColor: AccentColorPreference
  location: UserLocation | null
  ttsVoice: TtsVoice
  thinking: boolean
  reasoningEffort: ReasoningEffort
  search: boolean
  /** 自动朗读：每次回答完成后自动用朗读音色朗读 */
  autoRead: boolean
  siderCollapsed: boolean
  /** 全局自定义系统提示词；为空时使用协议默认提示词 */
  systemPrompt: string
  /** 系统提示词库：多条具名的自定义系统提示词 */
  systemPromptPresets: SystemPromptPreset[]
  /** 当前启用的系统提示词预设 id；null 表示使用默认提示词 */
  activeSystemPromptId: string | null
  /** 聊天背景 */
  chatBackground: ChatBackgroundPreference
  /** 自定义背景图片（data URL）；仅 chatBackground === 'image' 时使用 */
  chatBackgroundImage: string
  /** 聊天正文字号 */
  fontSize: FontSizePreference
  /** 独立语音服务配置：ASR/TTS 可选 deepseek、OpenAI 兼容或系统语音 */
  voiceService: VoiceServiceSettings
  /** 独立搜索服务配置：provider 为 deepseek 时用原生搜索工具；custom 用自定义 HTTP 搜索端点 */
  searchService: SearchServiceSettings
  /** 基础模型参数：null 表示不传，使用服务商默认 */
  modelParams: ModelParamsSettings
  /** 轻量辅助模型（自动标题、历史浓缩），null 表示使用当前对话模型 */
  utilityModel: { apiId: string; model: string } | null
  /** 超过上下文预算或手动浓缩前自动用模型摘要早先轮次 */
  smartCompaction: boolean
  /** 可选端到端加密 WebDAV 备份 */
  webdavSync: WebDavSyncSettings
  /** 可选轻量 HTTP MCP 远程工具（默认关闭并隐藏） */
  mcpService: McpServiceSettings
  /** iOS 原生壳锁屏开关（Face ID / 密码） */
  biometricLock: boolean
}

const KEYS = {
  /** 旧版单 API 设置，仅用于迁移 */
  legacyApiKey: 'chat-demo:api-key',
  legacyApiOrigin: 'chat-demo:api-origin',
  apiConfigs: 'chat-demo:api-configs',
  activeApiId: 'chat-demo:active-api-id',
  locale: 'chat-demo:locale',
  location: 'chat-demo:location',
  themePreference: 'chat-demo:theme-preference',
  accentColor: 'chat-demo:accent-color',
  ttsVoice: 'chat-demo:tts-voice',
  thinking: 'chat-demo:thinking',
  reasoningEffort: 'chat-demo:reasoning-effort',
  search: 'chat-demo:search',
  autoRead: 'chat-demo:auto-read',
  siderCollapsed: 'chat-demo:sider-collapsed',
  systemPrompt: 'chat-demo:system-prompt',
  systemPromptPresets: 'chat-demo:system-prompt-presets',
  activeSystemPromptId: 'chat-demo:active-system-prompt-id',
  chatBackground: 'chat-demo:chat-background',
  chatBackgroundImage: 'chat-demo:chat-background-image',
  fontSize: 'chat-demo:font-size',
  voiceService: 'chat-demo:voice-service',
  searchService: 'chat-demo:search-service',
  modelParams: 'chat-demo:model-params',
  utilityModel: 'chat-demo:utility-model',
  smartCompaction: 'chat-demo:smart-compaction',
  webdavSync: 'chat-demo:webdav-sync',
  mcpService: 'chat-demo:mcp-service',
  biometricLock: 'chat-demo:biometric-lock',
} as const


/** 原生安全存储桥：iOS 由 WKWebView 注入 __chatDemoSecureStorage（Keychain），Android 由 addJavascriptInterface 注入 chatDemoSecure（EncryptedSharedPreferences）。 */
type SecureStorageBridge = {
  get: (key: string) => string
  set: (key: string, value: string) => boolean | string | undefined
}

const SECURE_API_KEY_PREFIX = 'chat-demo:api-key:'

const getSecureStorageBridge = (): SecureStorageBridge | null => {
  const scope = globalThis as unknown as {
    chatDemoSecure?: SecureStorageBridge
    __chatDemoSecureStorage?: SecureStorageBridge
  }
  return scope.chatDemoSecure ?? scope.__chatDemoSecureStorage ?? null
}

const readSecureApiKey = (id: string): string => {
  try {
    return getSecureStorageBridge()?.get(SECURE_API_KEY_PREFIX + id) ?? ''
  } catch {
    return ''
  }
}

const writeSecureApiKey = (id: string, value: string): boolean => {
  const bridge = getSecureStorageBridge()
  if (!bridge) {
    return false
  }
  try {
    const result = bridge.set(SECURE_API_KEY_PREFIX + id, value)
    if (result === false || result === 'err') {
      return false
    }
    if (!value) {
      return true
    }
    // 回读校验确认原生安全存储确实持久化成功，否则由调用方回退到 localStorage。
    return readSecureApiKey(id) === value
  } catch {
    return false
  }
}

/** 有原生安全存储且回读确认成功时，localStorage 仅写脱敏配置；若原生存储写入/回读失败，则保留于 localStorage 避免密钥静默丢失。 */
export const persistApiConfigs = (apiConfigs: ApiConfig[]) => {
  const bridge = getSecureStorageBridge()
  if (!bridge) {
    write(KEYS.apiConfigs, JSON.stringify(apiConfigs))
    return
  }
  const serialized = apiConfigs.map((config) => {
    if (!config.apiKey) {
      writeSecureApiKey(config.id, '')
      return { ...config, apiKey: '' }
    }
    const stored = writeSecureApiKey(config.id, config.apiKey)
    return { ...config, apiKey: stored ? '' : config.apiKey }
  })
  write(KEYS.apiConfigs, JSON.stringify(serialized))
}

/** 新建 API 与默认配置使用的常用模型 */
export const DEFAULT_API_MODELS: readonly string[] = ['deepseek-flash', 'deepseek-v4-pro']

const read = (key: string) => {
  try {
    return localStorage.getItem(key)
  } catch {
    return null
  }
}

const write = (key: string, value: string | null) => {
  try {
    if (value === null) {
      localStorage.removeItem(key)
    } else {
      localStorage.setItem(key, value)
    }
  } catch {
    // 存储不可用时只在内存中生效
  }
}

/**
 * 解析 API 地址：空输入表示使用默认地址，origin 为 null；只保留协议、主机与路径，
 * 去掉末尾斜杠；非法地址（非 http(s)、带参数、锚点或账号密码）返回 ok: false。
 */
export const parseApiOrigin = (
  input: string
): { ok: true; origin: string | null } | { ok: false } => {
  const value = input.trim()
  if (!value) {
    return { ok: true, origin: null }
  }
  try {
    const url = new URL(value)
    if (
      (url.protocol !== 'http:' && url.protocol !== 'https:') ||
      url.username ||
      url.password ||
      url.search ||
      url.hash
    ) {
      return { ok: false }
    }
    const path = url.pathname.replace(/\/+$/, '')
    const origin = `${url.origin}${path === '/' ? '' : path}`
    return { ok: true, origin: origin === DEFAULT_API_ORIGIN ? null : origin }
  } catch {
    return { ok: false }
  }
}

/** 去掉空项、首尾空白并去重；模型 ID 区分大小写 */
const normalizeModels = (models: unknown): string[] => {
  if (!Array.isArray(models)) {
    return []
  }
  return [
    ...new Set(
      models
        .filter((model): model is string => typeof model === 'string')
        .map((model) => model.trim())
        .filter(Boolean)
    ),
  ]
}

const normalizeOrigin = (value: unknown): string => {
  const parsed = parseApiOrigin(typeof value === 'string' ? value : '')
  return parsed.ok ? (parsed.origin ?? DEFAULT_API_ORIGIN) : DEFAULT_API_ORIGIN
}

/** 校验并规范化一套配置；名称或模型缺失时视为无效 */
export const normalizeApiConfig = (value: unknown): ApiConfig | null => {
  if (typeof value !== 'object' || value === null) {
    return null
  }
  const record = value as Record<string, unknown>
  const name = typeof record.name === 'string' ? record.name.trim() : ''
  const models = normalizeModels(record.models)
  if (!name || models.length === 0) {
    return null
  }
  const id = typeof record.id === 'string' && record.id ? record.id : createId()
  const model =
    typeof record.model === 'string' && models.includes(record.model)
      ? record.model
      : models[0]
  return {
    id,
    name,
    protocol: isApiProtocol(record.protocol) ? record.protocol : DEFAULT_API_PROTOCOL,
    origin: normalizeOrigin(record.origin),
    apiKey: readSecureApiKey(id) || (typeof record.apiKey === 'string' ? record.apiKey.trim() : ''),
    models,
    model,
  }
}

/** 首次使用时的默认配置；沿用旧版单 API 设置里已保存的地址与 Key */
const createDefaultApiConfig = (): ApiConfig => {
  const legacyOrigin = read(KEYS.legacyApiOrigin)
  return {
    id: 'default',
    name: 'DeepSeek',
    protocol: DEFAULT_API_PROTOCOL,
    origin: normalizeOrigin(legacyOrigin),
    apiKey: read(KEYS.legacyApiKey) ?? '',
    models: [...DEFAULT_API_MODELS],
    model: DEFAULT_API_MODELS[0],
  }
}

/** 读取已保存的多 API 配置；没有或全部无效时回退到默认配置 */
const initialApiConfigs = (): ApiConfig[] => {
  const raw = read(KEYS.apiConfigs)
  if (raw) {
    try {
      const parsed: unknown = JSON.parse(raw)
      if (Array.isArray(parsed)) {
        const seen = new Set<string>()
        const configs = parsed
          .map(normalizeApiConfig)
          .filter((config): config is ApiConfig => {
            if (!config || seen.has(config.id)) {
              return false
            }
            seen.add(config.id)
            return true
          })
        if (configs.length > 0) {
          return configs
        }
      }
    } catch {
      // 配置损坏时回退到默认配置
    }
  }
  return [createDefaultApiConfig()]
}

const initialConfigs = initialApiConfigs()
if (getSecureStorageBridge()) {
  // 旧版本把 Key 存在 localStorage：升级后第一次启动搬进系统安全存储并抹掉明文。
  const hasPlaintext = initialConfigs.some((config) => config.apiKey)
  if (hasPlaintext) {
    persistApiConfigs(initialConfigs)
  }
}

const initialActiveApiId = (): string => {
  const saved = read(KEYS.activeApiId)
  return initialConfigs.some((config) => config.id === saved)
    ? (saved as string)
    : initialConfigs[0].id
}

/** 位置选择模式跟随浏览器语言，与应用内选择的界面语言无关。 */
export const isChineseBrowser = (): boolean =>
  (typeof navigator === 'undefined' ? 'zh' : navigator.language).toLowerCase().startsWith('zh')

const initialLocale = (): Locale => {
  const saved = read(KEYS.locale)
  if (saved === 'zh-CN' || saved === 'en-US') {
    return saved
  }
  return isChineseBrowser() ? 'zh-CN' : 'en-US'
}

const initialLocation = (): UserLocation | null => {
  try {
    const location = normalizeLocation(JSON.parse(read(KEYS.location) ?? 'null'))
    if (!location) {
      return null
    }
    return isChineseBrowser()
      ? location.region === 'CN' && location.province
        ? location
        : null
      : { region: location.region }
  } catch {
    return null
  }
}

/** 未保存过时跟随系统 */
const initialThemePreference = (): ThemePreference => {
  const saved = read(KEYS.themePreference)
  return saved === 'light' || saved === 'dark' ? saved : 'system'
}

/** 未保存过时使用服务端默认音色 stella（海星） */
const initialTtsVoice = (): TtsVoice => (read(KEYS.ttsVoice) === 'tide' ? 'tide' : 'stella')

export const DEFAULT_VOICE_SERVICE: VoiceServiceSettings = {
  asr: 'deepseek',
  tts: 'deepseek',
  origin: '',
  apiKey: '',
  asrModel: 'whisper-1',
  ttsModel: 'tts-1',
  ttsVoice: 'alloy',
}

const hasNativeSpeechBridge = (): boolean =>
  typeof window !== 'undefined' &&
  Boolean((window as { __chatDemoNativeSpeech?: unknown }).__chatDemoNativeSpeech)

export const normalizeVoiceService = (value: Partial<VoiceServiceSettings>): VoiceServiceSettings => ({
  asr:
    value.asr === 'openai-compatible'
      ? 'openai-compatible'
      : value.asr === 'system' && hasNativeSpeechBridge()
        ? 'system'
        : 'deepseek',
  tts: value.tts === 'openai-compatible' || value.tts === 'system' ? value.tts : 'deepseek',
  origin: typeof value.origin === 'string' ? value.origin : '',
  apiKey: typeof value.apiKey === 'string' ? value.apiKey : '',
  asrModel: typeof value.asrModel === 'string' && value.asrModel ? value.asrModel : 'whisper-1',
  ttsModel: typeof value.ttsModel === 'string' && value.ttsModel ? value.ttsModel : 'tts-1',
  ttsVoice: typeof value.ttsVoice === 'string' && value.ttsVoice ? value.ttsVoice : 'alloy',
})

const initialVoiceService = (): VoiceServiceSettings => {
  try {
    const raw = read(KEYS.voiceService)
    if (!raw) {return { ...DEFAULT_VOICE_SERVICE }}
    return normalizeVoiceService(JSON.parse(raw) as Partial<VoiceServiceSettings>)
  } catch {
    return { ...DEFAULT_VOICE_SERVICE }
  }
}

export const normalizeFontSize = (value: string | null): FontSizePreference =>
  value === 'large' || value === 'xlarge' ? value : 'standard'

export const normalizeAccentColor = (value: string | null): AccentColorPreference =>
  value === 'amber' || value === 'terracotta' || value === 'sage' || value === 'mist'
    ? value
    : 'monochrome'

export const normalizeChatBackground = (value: string | null): ChatBackgroundPreference =>
  value === 'warm' || value === 'mist' || value === 'sage' || value === 'image' ? value : 'default'

export const DEFAULT_MODEL_PARAMS: ModelParamsSettings = { temperature: null, maxTokens: null, contextBudgetTokens: null }

const initialModelParams = (): ModelParamsSettings => {
  try {
    const raw = read(KEYS.modelParams)
    if (!raw) {return { ...DEFAULT_MODEL_PARAMS }}
    const v = JSON.parse(raw) as Partial<ModelParamsSettings>
    return {
      temperature: typeof v.temperature === 'number' && Number.isFinite(v.temperature) ? v.temperature : null,
      maxTokens: typeof v.maxTokens === 'number' && Number.isFinite(v.maxTokens) ? v.maxTokens : null,
      contextBudgetTokens: typeof v.contextBudgetTokens === 'number' && Number.isFinite(v.contextBudgetTokens) ? v.contextBudgetTokens : null,
    }
  } catch {
    return { ...DEFAULT_MODEL_PARAMS }
  }
}

export const DEFAULT_SEARCH_SERVICE: SearchServiceSettings = { provider: 'deepseek', endpoint: '', apiKey: '' }

const initialSearchService = (): SearchServiceSettings => {
  try {
    const raw = read(KEYS.searchService)
    if (!raw) {return { ...DEFAULT_SEARCH_SERVICE }}
    const value = JSON.parse(raw) as Partial<SearchServiceSettings>
    return {
      provider: value.provider === 'custom' ? 'custom' : 'deepseek',
      endpoint: typeof value.endpoint === 'string' ? value.endpoint : '',
      apiKey: typeof value.apiKey === 'string' ? value.apiKey : '',
    }
  } catch {
    return { ...DEFAULT_SEARCH_SERVICE }
  }
}

export type InitialSystemPromptState = Pick<Settings, 'systemPrompt' | 'systemPromptPresets' | 'activeSystemPromptId'>

/**
 * 读取系统提示词库。旧版只有一个 chat-demo:system-prompt 文本：
 * 首次升级时把它转成一条名为「我的提示词」的预设，旧数据不丢。
 */
const initialSystemPromptState = (): InitialSystemPromptState => {
  try {
    const raw = read(KEYS.systemPromptPresets)
    if (raw) {
      const systemPromptPresets = normalizeSystemPromptPresets(JSON.parse(raw))
      const savedActiveId = read(KEYS.activeSystemPromptId)
      const active = systemPromptPresets.find((preset) => preset.id === savedActiveId)
      if (systemPromptPresets.length > 0) {
        return {
          systemPrompt: active ? active.content : '',
          systemPromptPresets,
          activeSystemPromptId: active ? active.id : null,
        }
      }
    }
    const legacy = (read(KEYS.systemPrompt) ?? '').trim()
    if (legacy) {
      const preset: SystemPromptPreset = {
        id: createId(),
        name: '我的提示词',
        content: legacy,
        updatedAt: Date.now(),
      }
      write(KEYS.systemPromptPresets, JSON.stringify([preset]))
      write(KEYS.activeSystemPromptId, preset.id)
      return { systemPrompt: legacy, systemPromptPresets: [preset], activeSystemPromptId: preset.id }
    }
  } catch {
    // 提示词库损坏时按空库处理，不阻塞启动
  }
  return { systemPrompt: '', systemPromptPresets: [], activeSystemPromptId: null }
}

const initialUtilityModel = (): { apiId: string; model: string } | null => {
  try {
    const raw = read(KEYS.utilityModel)
    if (!raw) {
      return null
    }
    const parsed = JSON.parse(raw) as Partial<{ apiId: string; model: string }>
    if (typeof parsed.apiId === 'string' && parsed.apiId && typeof parsed.model === 'string' && parsed.model) {
      return { apiId: parsed.apiId, model: parsed.model }
    }
  } catch {
    // 忽略损坏数据
  }
  return null
}

export const DEFAULT_WEBDAV_SYNC: WebDavSyncSettings = {
  enabled: false,
  endpoint: '',
  username: '',
  password: '',
  filename: 'sola-backup.enc',
}

const initialWebDavSync = (): WebDavSyncSettings => {
  try {
    const raw = read(KEYS.webdavSync)
    if (!raw) {
      return { ...DEFAULT_WEBDAV_SYNC }
    }
    const v = JSON.parse(raw) as Partial<WebDavSyncSettings>
    return {
      enabled: v.enabled === true,
      endpoint: typeof v.endpoint === 'string' ? v.endpoint : '',
      username: typeof v.username === 'string' ? v.username : '',
      password: typeof v.password === 'string' ? v.password : '',
      filename: typeof v.filename === 'string' && v.filename.trim() ? v.filename : 'sola-backup.enc',
    }
  } catch {
    return { ...DEFAULT_WEBDAV_SYNC }
  }
}

export const DEFAULT_MCP_SERVICE: McpServiceSettings = {
  enabled: false,
  endpoint: '',
  apiKey: '',
}

const initialMcpService = (): McpServiceSettings => {
  try {
    const raw = read(KEYS.mcpService)
    if (!raw) {
      return { ...DEFAULT_MCP_SERVICE }
    }
    const v = JSON.parse(raw) as Partial<McpServiceSettings>
    return {
      enabled: v.enabled === true,
      endpoint: typeof v.endpoint === 'string' ? v.endpoint : '',
      apiKey: typeof v.apiKey === 'string' ? v.apiKey : '',
    }
  } catch {
    return { ...DEFAULT_MCP_SERVICE }
  }
}

const initialSystemPrompt = initialSystemPromptState()

const normalizeReasoningEffort = (value: string | null): ReasoningEffort =>
  value === 'low' || value === 'high' ? value : 'medium'

export const useSettings = create<Settings>(() => ({
  apiConfigs: initialConfigs,
  activeApiId: initialActiveApiId(),
  locale: initialLocale(),
  themePreference: initialThemePreference(),
  accentColor: normalizeAccentColor(read(KEYS.accentColor)),
  location: initialLocation(),
  ttsVoice: initialTtsVoice(),
  thinking: read(KEYS.thinking) === 'true',
  reasoningEffort: normalizeReasoningEffort(read(KEYS.reasoningEffort)),
  search: read(KEYS.search) === 'true',
  autoRead: read(KEYS.autoRead) === 'true',
  siderCollapsed: read(KEYS.siderCollapsed) === 'true',
  systemPrompt: initialSystemPrompt.systemPrompt,
  systemPromptPresets: initialSystemPrompt.systemPromptPresets,
  activeSystemPromptId: initialSystemPrompt.activeSystemPromptId,
  chatBackground: normalizeChatBackground(read(KEYS.chatBackground)),
  chatBackgroundImage: read(KEYS.chatBackgroundImage) ?? '',
  fontSize: normalizeFontSize(read(KEYS.fontSize)),
  voiceService: initialVoiceService(),
  searchService: initialSearchService(),
  modelParams: initialModelParams(),
  utilityModel: initialUtilityModel(),
  smartCompaction: read(KEYS.smartCompaction) !== 'false',
  webdavSync: initialWebDavSync(),
  mcpService: initialMcpService(),
  biometricLock: read(KEYS.biometricLock) === 'true',
}))

const commitApiConfigs = (apiConfigs: ApiConfig[], activeApiId?: string) => {
  persistApiConfigs(apiConfigs)
  if (activeApiId !== undefined) {
    write(KEYS.activeApiId, activeApiId)
    useSettings.setState({ apiConfigs, activeApiId })
  } else {
    useSettings.setState({ apiConfigs })
  }
}

/** 当前生效的 API 配置 */
export const getActiveApiConfig = (): ApiConfig => {
  const { apiConfigs, activeApiId } = useSettings.getState()
  return apiConfigs.find((config) => config.id === activeApiId) ?? apiConfigs[0]
}

export const getApiConfigById = (id: string): ApiConfig | undefined =>
  useSettings.getState().apiConfigs.find((config) => config.id === id)

export type ConfiguredModelOption = {
  apiId: string
  apiName: string
  protocol: ApiProtocol
  model: string
}

const isLocalEndpoint = (origin: string): boolean => {
  try {
    const { hostname } = new URL(origin)
    return hostname === 'localhost' || hostname === '127.0.0.1' || hostname === '[::1]'
  } catch {
    return false
  }
}

/** 列出当前可用的多模型选项（包含激活服务及已填写 Key 或本机地址的服务） */
export const listConfiguredModelOptions = (): ConfiguredModelOption[] => {
  const { apiConfigs, activeApiId } = useSettings.getState()
  const active = apiConfigs.find((c) => c.id === activeApiId) ?? apiConfigs[0]
  return apiConfigs
    .filter((config) => config.id === active?.id || Boolean(config.apiKey.trim()) || isLocalEndpoint(config.origin))
    .flatMap((config) =>
      config.models.map((model) => ({
        apiId: config.id,
        apiName: config.name,
        protocol: config.protocol,
        model,
      }))
    )
}

/** 当前生效的 API 地址；请求时读取，设置中切换后立即对后续请求生效 */
export const getApiOrigin = (): string => getActiveApiConfig().origin

/** 当前生效的 API Key */
export const getActiveApiKey = (): string => getActiveApiConfig().apiKey

/** 当前生效的模型 */
export const getActiveModel = (): string => getActiveApiConfig().model

/** 切换使用的 API 配置，沿用该配置上次选择的模型 */
export const setActiveApi = (id: string) => {
  const { apiConfigs, activeApiId } = useSettings.getState()
  if (id === activeApiId || !apiConfigs.some((config) => config.id === id)) {
    return
  }
  write(KEYS.activeApiId, id)
  useSettings.setState({ activeApiId: id })
}

/** 选择某个配置下的模型；同时切换到该配置，供输入框的模型菜单使用 */
export const selectModel = (configId: string, model: string) => {
  const { apiConfigs } = useSettings.getState()
  const config = apiConfigs.find((item) => item.id === configId)
  if (!config || !config.models.includes(model)) {
    return
  }
  if (config.id === useSettings.getState().activeApiId && config.model === model) {
    return
  }
  commitApiConfigs(
    apiConfigs.map((item) => (item.id === configId ? { ...item, model } : item)),
    configId
  )
}

/** 新增 API 配置；是否切换为当前使用由调用方决定 */
export const addApiConfig = (input: ApiConfigInput): ApiConfig => {
  const models = normalizeModels(input.models)
  if (models.length === 0) {
    throw new Error('API config requires at least one model')
  }
  const config: ApiConfig = {
    ...input,
    id: createId(),
    protocol: isApiProtocol(input.protocol) ? input.protocol : DEFAULT_API_PROTOCOL,
    origin: normalizeOrigin(input.origin),
    apiKey: input.apiKey.trim(),
    models,
    model: models.includes(input.model) ? input.model : models[0],
  }
  commitApiConfigs([...useSettings.getState().apiConfigs, config])
  return config
}

/** 更新 API 配置；模型列表变化后自动修正当前模型 */
export const updateApiConfig = (id: string, input: ApiConfigInput) => {
  const { apiConfigs } = useSettings.getState()
  if (!apiConfigs.some((config) => config.id === id)) {
    return
  }
  const models = normalizeModels(input.models)
  if (models.length === 0) {
    return
  }
  commitApiConfigs(
    apiConfigs.map((config) =>
      config.id === id
        ? {
            ...config,
            name: input.name.trim(),
            protocol: isApiProtocol(input.protocol) ? input.protocol : DEFAULT_API_PROTOCOL,
            origin: normalizeOrigin(input.origin),
            apiKey: input.apiKey.trim(),
            models,
            model: models.includes(input.model) ? input.model : models[0],
          }
        : config
    )
  )
}

/** 删除 API 配置；至少保留一套，删除当前配置时切换到第一套剩余配置 */
export const deleteApiConfig = (id: string) => {
  const { apiConfigs, activeApiId } = useSettings.getState()
  if (apiConfigs.length <= 1 || !apiConfigs.some((config) => config.id === id)) {
    return
  }
  const next = apiConfigs.filter((config) => config.id !== id)
  commitApiConfigs(next, activeApiId === id ? next[0].id : activeApiId)
}

export const setLocale = (locale: Locale) => {
  write(KEYS.locale, locale)
  useSettings.setState({ locale })
}

export const setLocation = (value: UserLocation | null) => {
  const location = normalizeLocation(value)
  write(KEYS.location, location ? JSON.stringify(location) : null)
  useSettings.setState({ location })
}

export const setThemePreference = (themePreference: ThemePreference) => {
  write(KEYS.themePreference, themePreference)
  useSettings.setState({ themePreference })
}

export const setAccentColor = (accentColor: AccentColorPreference) => {
  write(KEYS.accentColor, accentColor)
  useSettings.setState({ accentColor })
}

export const setTtsVoice = (ttsVoice: TtsVoice) => {
  write(KEYS.ttsVoice, ttsVoice)
  useSettings.setState({ ttsVoice })
}

export const setThinking = (thinking: boolean) => {
  write(KEYS.thinking, String(thinking))
  useSettings.setState({ thinking })
}

export const setReasoningEffort = (reasoningEffort: ReasoningEffort) => {
  write(KEYS.reasoningEffort, reasoningEffort)
  useSettings.setState({ reasoningEffort })
}

export const setSearch = (search: boolean) => {
  write(KEYS.search, String(search))
  useSettings.setState({ search })
}

export const setAutoRead = (autoRead: boolean) => {
  write(KEYS.autoRead, String(autoRead))
  useSettings.setState({ autoRead })
}

export const setSiderCollapsed = (siderCollapsed: boolean) => {
  write(KEYS.siderCollapsed, String(siderCollapsed))
  useSettings.setState({ siderCollapsed })
}

export const setSystemPrompt = (systemPrompt: string) => {
  write(KEYS.systemPrompt, systemPrompt)
  useSettings.setState({ systemPrompt })
}

const commitSystemPromptPresets = (
  systemPromptPresets: SystemPromptPreset[],
  activeSystemPromptId: string | null
) => {
  const active = systemPromptPresets.find((preset) => preset.id === activeSystemPromptId)
  const systemPrompt = active?.content ?? ''
  write(KEYS.systemPromptPresets, JSON.stringify(systemPromptPresets))
  write(KEYS.activeSystemPromptId, activeSystemPromptId)
  write(KEYS.systemPrompt, systemPrompt)
  useSettings.setState({ systemPromptPresets, activeSystemPromptId, systemPrompt })
}

/** 新建系统提示词并立即启用 */
export const createSystemPromptPreset = (name: string, content: string): SystemPromptPreset => {
  const preset: SystemPromptPreset = {
    id: createId(),
    name: name.trim(),
    content,
    updatedAt: Date.now(),
  }
  commitSystemPromptPresets([...useSettings.getState().systemPromptPresets, preset], preset.id)
  return preset
}

/** 修改提示词；若它正被启用，同步更新请求使用的 systemPrompt */
export const updateSystemPromptPreset = (id: string, name: string, content: string) => {
  const nextName = name.trim()
  if (!nextName || !content.trim()) {
    return
  }
  commitSystemPromptPresets(
    useSettings
      .getState()
      .systemPromptPresets.map((preset) =>
        preset.id === id ? { ...preset, name: nextName, content, updatedAt: Date.now() } : preset
      ),
    useSettings.getState().activeSystemPromptId
  )
}

/** 删除提示词；删除使用中的预设时回到默认提示词 */
export const deleteSystemPromptPreset = (id: string) => {
  const { systemPromptPresets, activeSystemPromptId } = useSettings.getState()
  const next = systemPromptPresets.filter((preset) => preset.id !== id)
  if (next.length === systemPromptPresets.length) {
    return
  }
  commitSystemPromptPresets(next, activeSystemPromptId === id ? null : activeSystemPromptId)
}

/** 启用一条提示词；传 null 回到默认提示词 */
export const activateSystemPromptPreset = (id: string | null) => {
  const { systemPromptPresets } = useSettings.getState()
  if (id !== null && !systemPromptPresets.some((preset) => preset.id === id)) {
    return
  }
  commitSystemPromptPresets(systemPromptPresets, id)
}

export const setChatBackground = (chatBackground: ChatBackgroundPreference) => {
  write(KEYS.chatBackground, chatBackground)
  useSettings.setState({ chatBackground })
}

export const setChatBackgroundImage = (chatBackgroundImage: string) => {
  if (chatBackgroundImage) {
    write(KEYS.chatBackgroundImage, chatBackgroundImage)
  } else {
    write(KEYS.chatBackgroundImage, null)
  }
  useSettings.setState({ chatBackgroundImage })
}

export const setFontSize = (fontSize: FontSizePreference) => {
  write(KEYS.fontSize, fontSize)
  useSettings.setState({ fontSize })
}
export const setVoiceService = (patch: Partial<VoiceServiceSettings>) => {
  const next = normalizeVoiceService({ ...useSettings.getState().voiceService, ...patch })
  write(KEYS.voiceService, JSON.stringify(next))
  useSettings.setState({ voiceService: next })
}
export const setSearchService = (patch: Partial<SearchServiceSettings>) => {
  const next = { ...useSettings.getState().searchService, ...patch }
  write(KEYS.searchService, JSON.stringify(next))
  useSettings.setState({ searchService: next })
}
export const setModelParams = (patch: Partial<ModelParamsSettings>) => {
  const next = { ...useSettings.getState().modelParams, ...patch }
  write(KEYS.modelParams, JSON.stringify(next))
  useSettings.setState({ modelParams: next })
}

export const setBiometricLock = (biometricLock: boolean) => {
  write(KEYS.biometricLock, String(biometricLock))
  useSettings.setState({ biometricLock })
}

export const setUtilityModel = (utilityModel: { apiId: string; model: string } | null) => {
  write(KEYS.utilityModel, utilityModel ? JSON.stringify(utilityModel) : null)
  useSettings.setState({ utilityModel })
}

export const setSmartCompaction = (smartCompaction: boolean) => {
  write(KEYS.smartCompaction, String(smartCompaction))
  useSettings.setState({ smartCompaction })
}

export const setWebDavSync = (patch: Partial<WebDavSyncSettings>) => {
  const next = { ...useSettings.getState().webdavSync, ...patch }
  write(KEYS.webdavSync, JSON.stringify(next))
  useSettings.setState({ webdavSync: next })
}

export const setMcpService = (patch: Partial<McpServiceSettings>) => {
  const next = { ...useSettings.getState().mcpService, ...patch }
  write(KEYS.mcpService, JSON.stringify(next))
  useSettings.setState({ mcpService: next })
}
