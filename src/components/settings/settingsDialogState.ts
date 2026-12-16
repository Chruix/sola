import { create } from 'zustand'
import { getActiveApiConfig, getActiveApiKey } from '../../services/settings.js'

/** 设置弹窗的分组：通用设置 / API 管理 / 数据管理 */
export type SettingsSection = 'general' | 'api' | 'data' | 'about'

export type MobileSettingsSubpage = 'voice' | null

/** 设置弹窗：侧边栏底部、没有 API Key 时的操作与 401 提示都可以打开；section 为打开时选中的分组 */
export const useSettingsDialog = create(() => ({
  open: false,
  section: 'general' as SettingsSection,
  mobilePage: null as MobileSettingsSubpage,
}))

export const openSettings = (section: SettingsSection, mobilePage: MobileSettingsSubpage = null) =>
  useSettingsDialog.setState({ open: true, section, mobilePage })

export const closeSettings = () => useSettingsDialog.setState({ open: false, mobilePage: null })

/** 当前 API 没有 Key 时打开设置并选中「API 管理」，返回是否已有 Key */
export const ensureApiKey = () => {
  const config = getActiveApiConfig()
  // OpenAI 兼容协议允许不填 Key（Ollama / LM Studio 等本地服务）；是否可用由服务端校验决定。
  if (getActiveApiKey() || config.protocol === 'openai') {
    return true
  }
  openSettings('api')
  return false
}