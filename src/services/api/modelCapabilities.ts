import { getProtocolCapabilities, type ApiProtocol, type ApiProtocolCapabilities } from './protocols.js'

/**
 * 模型级能力推断（在协议级能力上叠加）。
 * 仅对命名可识别的常见模型族群启用：名称只是线索而非权威——未知模型沿用协议级能力。
 * - OpenAI: o1/o3/o4/gpt-5/含 reasoning 的模型推断可开启 thinking；gpt-4o/4.1/5/vision/llava 推断 vision。
 * - Anthropic: claude-3-7、claude-4 系列推断 thinking。
 */
export const getModelCapabilities = (protocol: ApiProtocol, model: string): ApiProtocolCapabilities => {
  const base = getProtocolCapabilities(protocol)
  const name = model.toLowerCase()
  if (protocol === 'openai') {
    const thinking = /(^|[/:])o[134](?:$|[-.:])|gpt-5|reasoning|thinking/.test(name)
    const vision = /gpt-4o|gpt-4\.1|gpt-5|vision|llava/.test(name)
    return { ...base, thinking: base.thinking || thinking, vision: base.vision || vision }
  }
  if (protocol === 'deepseek') {
    // 实测服务端报错：deepseek-v4-pro 不支持服务端工具调用（deepseek_web_search/read_url）与自动标题。
    if (/deepseek-v4-pro/i.test(name)) {
      return { ...base, search: false, autoTitle: false }
    }
    return base
  }
  if (protocol === 'anthropic') {
    const thinking = /claude-(3[-.]7|4)/.test(name)
    return { ...base, thinking: base.thinking || thinking }
  }
  return base
}

/** 按模型能力清洗一次请求的能力开关；自定义搜索端点可在不原生支持搜索的模型上独立启用。 */
export const resolveRequestCapabilities = (
  protocol: ApiProtocol,
  model: string,
  requested: { thinking?: boolean; search?: boolean },
  searchProvider: 'deepseek' | 'custom' = 'deepseek'
): { thinking: boolean; search: boolean } => {
  const capabilities = getModelCapabilities(protocol, model)
  return {
    thinking: requested.thinking === true && capabilities.thinking,
    search: requested.search === true && (capabilities.search || searchProvider === 'custom'),
  }
}
