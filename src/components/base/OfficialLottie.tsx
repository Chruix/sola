import { useEffect, useRef } from 'react'
import * as lottieNamespace from 'lottie-web'
import type { AnimationItem, LottiePlayer } from 'lottie-web'

// lottie-web 是 CommonJS 包：不同打包器/TS 设置下 default 互操作形态不同，这里两种都兼容。
const lottieModule = lottieNamespace as unknown as {
  default?: LottiePlayer
  loadAnimation?: LottiePlayer['loadAnimation']
}
const lottie: LottiePlayer =
  typeof lottieModule.loadAnimation === 'function'
    ? (lottieNamespace as unknown as LottiePlayer)
    : (lottieModule.default as LottiePlayer)

type AnimationData = Record<string, unknown> & {
  ip?: number
  op: number
}

const cloneData = (data: AnimationData): AnimationData => JSON.parse(JSON.stringify(data)) as AnimationData

/**
 * 官方网页同款 Lottie 开关图标（深度思考 / 智能搜索）：
 * 关闭时停在首帧，开启时停在末帧；切换时与官方一致播放当前帧到目标帧的区间。
 */
export const LottieToggleIcon = ({
  animationData,
  active,
  size = 16,
  label,
}: {
  animationData: AnimationData
  active: boolean
  size?: number
  label?: string
}) => {
  const hostRef = useRef<HTMLSpanElement>(null)
  const animRef = useRef<AnimationItem | null>(null)
  const activeRef = useRef(active)

  useEffect(() => {
    const host = hostRef.current
    if (!host) {
      return
    }
    const animation = lottie.loadAnimation({
      container: host,
      renderer: 'svg',
      loop: false,
      autoplay: false,
      animationData: cloneData(animationData),
    })
    animRef.current = animation
    activeRef.current = active
    const first = animationData.ip ?? 0
    const last = animationData.op - first - 1
    animation.goToAndStop(active ? last : first, true)
    return () => {
      animation.destroy()
      animRef.current = null
    }
    // 只在动画数据源变化时重建；active 变化由下面的 effect 播放区间。
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [animationData])

  useEffect(() => {
    const animation = animRef.current
    if (!animation) {
      return
    }
    const previous = activeRef.current
    activeRef.current = active
    if (previous === active) {
      return
    }
    const first = animationData.ip ?? 0
    const last = animationData.op - first - 1
    const target = active ? last : first
    animation.playSegments([Math.round(animation.currentFrame), target], true)
  }, [active, animationData])

  return (
    <span
      ref={hostRef}
      className="official-lottie"
      role={label ? 'img' : undefined}
      aria-label={label}
      aria-hidden={label ? undefined : true}
      style={{ width: size, height: size }}
    />
  )
}

/**
 * 官方 App 顶栏的自动朗读开关：开启时播放 auto_play_on，关闭时播放 auto_play_off。
 * 首次挂载直接显示目标状态末帧，之后的状态切换播放一次完整的 40 帧（100fps）过渡动画。
 */
export const LottieAutoPlayIcon = ({
  enabled,
  onAnimation,
  offAnimation,
  size = 24,
}: {
  enabled: boolean
  onAnimation: AnimationData
  offAnimation: AnimationData
  size?: number
}) => {
  const hostRef = useRef<HTMLSpanElement>(null)
  const animRef = useRef<AnimationItem | null>(null)
  const previousRef = useRef(enabled)

  useEffect(() => {
    const host = hostRef.current
    if (!host) {
      return
    }
    const data = enabled ? onAnimation : offAnimation
    const animation = lottie.loadAnimation({
      container: host,
      renderer: 'svg',
      loop: false,
      autoplay: false,
      animationData: cloneData(data),
    })
    animRef.current = animation
    const last = data.op - (data.ip ?? 0) - 1
    animation.goToAndStop(last, true)

    const previous = previousRef.current
    previousRef.current = enabled
    if (previous !== enabled) {
      animation.goToAndStop(0, true)
      animation.play()
    }

    return () => {
      animation.destroy()
      animRef.current = null
    }
  }, [enabled, onAnimation, offAnimation])

  return (
    <span
      ref={hostRef}
      className="official-lottie"
      aria-hidden="true"
      style={{ width: size, height: size }}
    />
  )
}
