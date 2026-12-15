import { create } from 'zustand'

type ComposerUiState = {
  /** 移动端按住说话模式由输入区与欢迎页共享，使欢迎页 CTA 与顶栏分段都能启动真实语音输入。 */
  voiceMode: boolean
  setVoiceMode: (value: boolean) => void
}

export const useComposerUi = create<ComposerUiState>((set) => ({
  voiceMode: false,
  setVoiceMode: (value) => set({ voiceMode: value }),
}))
