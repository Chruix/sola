import { create } from 'zustand'
import type { TranslationMessage } from '../../i18n/index.js'
import { ApiError } from '../api/client.js'
import { classifyApiError } from '../api/errors.js'
import { TTS_SAMPLE_RATE } from '../api/speech.js'
import { synthesizeAudio, systemSpeechAvailable } from '../voice/service.js'
import { useSettings } from '../settings.js'

/**
 * 朗读：同一时间只读一条回复。
 * 请求 TTS 的裸 PCM 流，边收边用 AudioContext 按顺序排程播放，首帧到达即出声。
 * 状态：loading（已请求、未出声）→ playing → 结束回到 idle。
 */
export type ReadAloudStatus = 'idle' | 'loading' | 'playing'

type ReadAloudState = {
  /** 正在朗读的回复 id */
  messageId: string | null
  status: ReadAloudStatus
}

export const useReadAloud = create<ReadAloudState>(() => ({ messageId: null, status: 'idle' }))

/** 首帧前多缓冲一点，减少网络抖动造成的断续 */
const START_DELAY = 0.1

let current: { controller: AbortController; context: AudioContext } | null = null

const finish = (controller: AbortController) => {
  if (current?.controller !== controller) {
    return
  }
  void current.context.close()
  current = null
  useReadAloud.setState({ messageId: null, status: 'idle' })
}

/** 将较长回复切分为连贯短句，使系统 TTS 首句零等待开播、支持开口立即打断 */
export const splitTtsSentences = (text: string): string[] => {
  const cleaned = text.replace(/\r\n/g, '\n').trim()
  if (!cleaned) {
    return []
  }
  const chunks = cleaned
    .split(/(?<=[。！？.!?\n])/)
    .map((part) => part.trim())
    .filter(Boolean)
  if (chunks.length <= 1) {
    return chunks
  }
  const merged: string[] = []
  for (const chunk of chunks) {
    const prev = merged.at(-1)
    if (prev && prev.length < 18) {
      merged[merged.length - 1] = `${prev} ${chunk}`
    } else {
      merged.push(chunk)
    }
  }
  return merged
}

/** 停止当前朗读（发送、停止生成、切换会话、VAD 开口打断等场景调用） */
export const stopReadAloud = () => {
  if (systemSpeechAvailable()) {
    window.speechSynthesis.cancel()
  }
  if (current) {
    const { controller } = current
    controller.abort()
    finish(controller)
  } else if (useReadAloud.getState().messageId !== null) {
    useReadAloud.setState({ messageId: null, status: 'idle' })
  }
}

/** 16-bit 小端 PCM 转成 Float32；奇数字节留到下一段 */
const toFloat32 = (bytes: Uint8Array) => {
  const samples = new Float32Array(bytes.length >> 1)
  const view = new DataView(bytes.buffer, bytes.byteOffset, samples.length * 2)
  for (let i = 0; i < samples.length; i++) {
    samples[i] = view.getInt16(i * 2, true) / 0x8000
  }
  return samples
}

export const describeReadAloudError = (error: unknown): TranslationMessage | string => {
  if (error instanceof ApiError && error.kind === 'protocol') {
    return error.message
  }
  // 400 表示这段正文服务端无法合成，与其余失败区分开
  if (error instanceof ApiError && error.status === 400) {
    return { key: 'ttsUnavailable' }
  }
  switch (classifyApiError(error)) {
    case 'unauthorized':
      return { key: 'apiKeyInvalidRetry' }
    case 'insufficientBalance':
      return { key: 'insufficientBalance' }
    case 'rateLimited':
      return { key: 'rateLimited' }
    default:
      return { key: 'ttsFailed' }
  }
}

/**
 * 开始朗读一条回复的正文；同一条正在朗读时调用等于停止。
 * 必须在点击事件中同步调用：AudioContext 需要用户手势才能出声。
 */
export const toggleReadAloud = (
  messageId: string,
  text: string,
  onError: (error: unknown) => void
) => {
  const reading = useReadAloud.getState().messageId
  stopReadAloud()
  if (reading === messageId) {
    return
  }
  const controller = new AbortController()
  const context = new AudioContext({ sampleRate: TTS_SAMPLE_RATE })
  current = { controller, context }
  useReadAloud.setState({ messageId, status: 'loading' })
  // 音色与 API 在开始朗读时读取，设置中切换后下一次朗读生效
  const setting = useSettings.getState()
  if (setting.voiceService.tts === 'system' && systemSpeechAvailable()) {
    window.speechSynthesis.cancel()
    const sentences = splitTtsSentences(text)
    if (sentences.length === 0) {
      finish(controller)
      return
    }
    let idx = 0
    const speakNext = () => {
      if (controller.signal.aborted || useReadAloud.getState().messageId !== messageId) {
        return
      }
      if (idx >= sentences.length) {
        finish(controller)
        return
      }
      const utterance = new SpeechSynthesisUtterance(sentences[idx++])
      utterance.onend = () => speakNext()
      utterance.onerror = (event) => {
        if (!controller.signal.aborted && useReadAloud.getState().messageId === messageId) {
          finish(controller)
          onError(new Error(event.error))
        }
      }
      if (idx === 1) {
        useReadAloud.setState({ status: 'playing' })
      }
      window.speechSynthesis.speak(utterance)
    }
    speakNext()
    return
  }

  void (async () => {
    let nextTime = 0
    let lastSource: AudioBufferSourceNode | null = null
    let rest = new Uint8Array(0)
    try {
      const synthesized = await synthesizeAudio(text, controller.signal)
      if (synthesized.kind === 'audio') {
        const decoded = await context.decodeAudioData(synthesized.data.slice(0))
        const source = context.createBufferSource()
        source.buffer = decoded
        source.connect(context.destination)
        source.onended = () => finish(controller)
        useReadAloud.setState({ status: 'playing' })
        source.start()
        return
      }
      const stream = synthesized.stream
      const reader = stream.getReader()
      controller.signal.addEventListener('abort', () => void reader.cancel().catch(() => {}))
      for (;;) {
        const { done, value } = await reader.read()
        if (done) {
          break
        }
        const bytes = new Uint8Array(rest.length + value.length)
        bytes.set(rest)
        bytes.set(value, rest.length)
        const samples = toFloat32(bytes)
        rest = bytes.slice(samples.length * 2)
        if (samples.length === 0) {
          continue
        }
        const buffer = context.createBuffer(1, samples.length, TTS_SAMPLE_RATE)
        buffer.copyToChannel(samples, 0)
        const source = context.createBufferSource()
        source.buffer = buffer
        source.connect(context.destination)
        // 网络慢于播放时从当前时间续上，不补播过去的时间
        nextTime = Math.max(nextTime, context.currentTime + (lastSource ? 0 : START_DELAY))
        source.start(nextTime)
        nextTime += buffer.duration
        lastSource = source
        if (useReadAloud.getState().status === 'loading') {
          useReadAloud.setState({ status: 'playing' })
        }
      }
      if (lastSource) {
        lastSource.onended = () => finish(controller)
      } else {
        finish(controller)
      }
    } catch (error) {
      if (!controller.signal.aborted) {
        finish(controller)
        onError(error)
      }
    }
  })()
}