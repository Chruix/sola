/** 从时域采样字节（0..255，中心 128）计算归一化 RMS 音量能量 [0, 1]。 */
export const computeRmsEnergy = (samples: Uint8Array): number => {
  if (samples.length === 0) {
    return 0
  }
  let sum = 0
  for (let i = 0; i < samples.length; i += 1) {
    const centered = (samples[i] - 128) / 128
    sum += centered * centered
  }
  const rms = Math.sqrt(sum / samples.length)
  return Math.min(1, Math.max(0, rms * 3.2))
}

export type VadEvent = 'speech_start' | 'speech_end' | 'barge_in' | null

export type VadOptions = {
  speechThreshold?: number
  bargeInThreshold?: number
  silenceMs?: number
  minSpeechMs?: number
}

/** 轻量 VAD 状态机：追踪起音、静音自动断句与 AI 朗读期开口打断（Barge-in）。 */
export class VadTracker {
  private readonly speechThreshold: number
  private readonly bargeInThreshold: number
  private readonly silenceMs: number
  private readonly minSpeechMs: number
  private speaking = false
  private speechStartedAt = 0
  private lastVoiceAt = 0
  private bargeInTriggered = false

  constructor(options: VadOptions = {}) {
    this.speechThreshold = options.speechThreshold ?? 0.045
    this.bargeInThreshold = options.bargeInThreshold ?? 0.085
    this.silenceMs = options.silenceMs ?? 1100
    this.minSpeechMs = options.minSpeechMs ?? 320
  }

  reset() {
    this.speaking = false
    this.speechStartedAt = 0
    this.lastVoiceAt = 0
    this.bargeInTriggered = false
  }

  step(energy: number, now: number, isAiSpeaking = false): VadEvent {
    if (isAiSpeaking && energy >= this.bargeInThreshold && !this.bargeInTriggered) {
      this.bargeInTriggered = true
      this.speaking = true
      this.speechStartedAt = now
      this.lastVoiceAt = now
      return 'barge_in'
    }
    if (!isAiSpeaking) {
      this.bargeInTriggered = false
    }
    if (energy >= this.speechThreshold) {
      this.lastVoiceAt = now
      if (!this.speaking) {
        this.speaking = true
        this.speechStartedAt = now
        return 'speech_start'
      }
      return null
    }
    if (this.speaking && now - this.lastVoiceAt >= this.silenceMs) {
      const duration = this.lastVoiceAt - this.speechStartedAt
      this.speaking = false
      if (duration >= this.minSpeechMs) {
        return 'speech_end'
      }
    }
    return null
  }
}
