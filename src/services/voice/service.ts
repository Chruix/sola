import { ApiError } from '../api/http.js'
import { synthesize, transcribe } from '../api/speech.js'
import { transcribeOpenAICompatible, synthesizeOpenAICompatible } from '../api/speech.js'
import { getActiveApiKey, useSettings } from '../settings.js'

/**
 * 统一语音服务适配层：ASR 与 TTS 可分别选择 deepseek / openai-compatible / system。
 * 默认沿用 deepseek（原功能），用户可在设置中独立切换。
 */
export const transcribeAudio = async (audio: Blob, signal?: AbortSignal): Promise<string> => {
  const voice = useSettings.getState().voiceService
  if (voice.asr === 'openai-compatible') {
    return transcribeOpenAICompatible(voice.origin, voice.apiKey, voice.asrModel, audio, signal)
  }
  if (voice.asr === 'system') {
    throw new ApiError('protocol', 'System ASR is not available in this browser')
  }
  return transcribe(getActiveApiKey(), audio, signal)
}

export type SynthesizedAudio =
  | { kind: 'pcm'; stream: ReadableStream<Uint8Array> }
  | { kind: 'audio'; data: ArrayBuffer }

export const synthesizeAudio = async (text: string, signal: AbortSignal): Promise<SynthesizedAudio> => {
  const voice = useSettings.getState()
  if (voice.voiceService.tts === 'openai-compatible') {
    return {
      kind: 'audio',
      data: await synthesizeOpenAICompatible(
        voice.voiceService.origin,
        voice.voiceService.apiKey,
        voice.voiceService.ttsModel,
        voice.voiceService.ttsVoice,
        text,
        signal
      ),
    }
  }
  if (voice.voiceService.tts === 'system') {
    throw new ApiError('protocol', 'System TTS is handled by readAloud')
  }
  return { kind: 'pcm', stream: await synthesize(getActiveApiKey(), text, voice.ttsVoice, signal) }
}

export const systemSpeechAvailable = (): boolean =>
  typeof window !== 'undefined' && 'speechSynthesis' in window && typeof SpeechSynthesisUtterance !== 'undefined'