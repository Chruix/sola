export type NativeSpeechEvent =
  | { type: 'partial'; text: string }
  | { type: 'final'; text: string }
  | { type: 'error'; message: string }

type NativeSpeechBridge = {
  start: (locale: string) => void
  stop: () => void
  cancel: () => void
}

type NativeSpeechWindow = Window & {
  __chatDemoNativeSpeech?: NativeSpeechBridge
  __chatDemoNativeSpeechCallback?: (event: NativeSpeechEvent) => void
}

/** 仅在注入了原生语音桥（iOS 壳）时为 true；普通浏览器与单测环境保持 false。 */
export const nativeSpeechAvailable = (): boolean =>
  typeof window !== 'undefined' && Boolean((window as NativeSpeechWindow).__chatDemoNativeSpeech)

/** 启动原生系统语音识别（iOS SFSpeechRecognizer），通过 callback 回传流式识别文本与结束结果。 */
export const startNativeSpeech = (
  locale: string,
  callbacks: {
    onPartial?: (text: string) => void
    onFinal: (text: string) => void
    onError: (message: string) => void
  }
): { stop: () => void; cancel: () => void } => {
  const win = window as NativeSpeechWindow
  const bridge = win.__chatDemoNativeSpeech
  if (!bridge) {
    callbacks.onError('Native speech bridge unavailable')
    return { stop: () => {}, cancel: () => {} }
  }

  let settled = false
  const cleanup = () => {
    if (win.__chatDemoNativeSpeechCallback === handleEvent) {
      delete win.__chatDemoNativeSpeechCallback
    }
  }

  const handleEvent = (event: NativeSpeechEvent) => {
    if (settled) {
      return
    }
    if (event.type === 'partial') {
      callbacks.onPartial?.(event.text)
      return
    }
    settled = true
    cleanup()
    if (event.type === 'final') {
      callbacks.onFinal(event.text)
    } else {
      callbacks.onError(event.message)
    }
  }

  win.__chatDemoNativeSpeechCallback = handleEvent
  bridge.start(locale)

  return {
    stop: () => {
      if (!settled) {
        bridge.stop()
      }
    },
    cancel: () => {
      if (!settled) {
        settled = true
        cleanup()
        bridge.cancel()
      }
    },
  }
}
