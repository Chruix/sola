import type { ApiProtocol } from './protocols.js'

/** 添加 API 时可一键套用的供应商模板；只填协议、地址与示例模型，不包含 Key。 */
export type ApiProviderPreset = {
  id: string
  name: string
  protocol: ApiProtocol
  origin: string
  /** 常见模型 ID，用户可改；留空时提示用户点「获取模型」 */
  models: string[]
  /** 本地服务通常不需要 API Key */
  keyOptional?: boolean
}

/** 常见供应商与本地模型服务。地址为各家官方文档的 OpenAI 兼容入口（或 Anthropic/DeepSeek 原生入口）。 */
export const API_PROVIDER_PRESETS: readonly ApiProviderPreset[] = [
  { id: 'deepseek', name: 'DeepSeek', protocol: 'deepseek', origin: 'https://api.deepseek.com', models: ['deepseek-flash', 'deepseek-v4-pro'] },
  { id: 'openai', name: 'OpenAI', protocol: 'openai', origin: 'https://api.openai.com/v1', models: [] },
  { id: 'anthropic', name: 'Anthropic', protocol: 'anthropic', origin: 'https://api.anthropic.com', models: [] },
  { id: 'gemini-native', name: 'Google Gemini（原生）', protocol: 'google', origin: 'https://generativelanguage.googleapis.com/v1beta', models: [] },
  { id: 'openrouter', name: 'OpenRouter', protocol: 'openai', origin: 'https://openrouter.ai/api/v1', models: [] },
  { id: 'siliconflow', name: '硅基流动', protocol: 'openai', origin: 'https://api.siliconflow.cn/v1', models: [] },
  { id: 'moonshot', name: 'Kimi / Moonshot', protocol: 'openai', origin: 'https://api.moonshot.cn/v1', models: [] },
  { id: 'zhipu', name: '智谱 GLM', protocol: 'openai', origin: 'https://open.bigmodel.cn/api/paas/v4', models: [] },
  { id: 'dashscope', name: '通义千问 / DashScope', protocol: 'openai', origin: 'https://dashscope.aliyuncs.com/compatible-mode/v1', models: [] },
  { id: 'groq', name: 'Groq', protocol: 'openai', origin: 'https://api.groq.com/openai/v1', models: [] },
  { id: 'gemini', name: 'Google Gemini（OpenAI 兼容）', protocol: 'openai', origin: 'https://generativelanguage.googleapis.com/v1beta/openai', models: [] },
  { id: 'xai', name: 'xAI Grok', protocol: 'openai', origin: 'https://api.x.ai/v1', models: [] },
  { id: 'mistral', name: 'Mistral', protocol: 'openai', origin: 'https://api.mistral.ai/v1', models: [] },
  { id: 'cerebras', name: 'Cerebras', protocol: 'openai', origin: 'https://api.cerebras.ai/v1', models: [] },
  { id: 'ollama', name: 'Ollama（本地）', protocol: 'openai', origin: 'http://localhost:11434/v1', models: [], keyOptional: true },
  { id: 'lmstudio', name: 'LM Studio（本地）', protocol: 'openai', origin: 'http://localhost:1234/v1', models: [], keyOptional: true },
]