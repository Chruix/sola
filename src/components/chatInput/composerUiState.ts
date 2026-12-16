import { create } from 'zustand'

export type ModelRef = {
  apiId: string
  model: string
}

type ComposerUiState = {
  /** 移动端按住说话模式由输入区与欢迎页共享，使欢迎页 CTA 与顶栏分段都能启动真实语音输入。 */
  voiceMode: boolean
  setVoiceMode: (value: boolean) => void
  /** 免提连续语音模式（VAD 自动断句发送 + 开口打断），默认关闭 */
  handsFreeVoice: boolean
  setHandsFreeVoice: (value: boolean) => void
  /** 麦克风实时音量能量 [0, 1]，驱动 VoiceOrb 呼吸脉冲 */
  voiceEnergy: number
  setVoiceEnergy: (value: number) => void
  /** 双模型并排对比的目标模型 B */
  compareTarget: ModelRef | null
  setCompareTarget: (value: ModelRef | null) => void
  /** 欢迎页无痕临时对话开关 */
  ephemeralMode: boolean
  setEphemeralMode: (value: boolean) => void
  /** 新对话准备套用的提示词预设 ID */
  pendingPresetId: string | null
  setPendingPresetId: (value: string | null) => void
  /** 模型与思考强度面板显示状态 */
  modelSheetOpen: boolean
  setModelSheetOpen: (value: boolean) => void
  /** 附件与工具面板显示状态 */
  attachmentSheetOpen: boolean
  setAttachmentSheetOpen: (value: boolean) => void
}

export const useComposerUi = create<ComposerUiState>((set) => ({
  voiceMode: false,
  setVoiceMode: (value) => set({ voiceMode: value }),
  handsFreeVoice: false,
  setHandsFreeVoice: (value) => set({ handsFreeVoice: value }),
  voiceEnergy: 0,
  setVoiceEnergy: (value) => set({ voiceEnergy: value }),
  compareTarget: null,
  setCompareTarget: (value) => set({ compareTarget: value }),
  ephemeralMode: false,
  setEphemeralMode: (value) => set({ ephemeralMode: value }),
  pendingPresetId: null,
  setPendingPresetId: (value) => set({ pendingPresetId: value }),
  modelSheetOpen: false,
  setModelSheetOpen: (value) => set({ modelSheetOpen: value }),
  attachmentSheetOpen: false,
  setAttachmentSheetOpen: (value) => set({ attachmentSheetOpen: value }),
}))
