import { useEffect, useState } from 'react'

const prefersReducedMotion = () =>
  typeof window !== 'undefined' && window.matchMedia('(prefers-reduced-motion: reduce)').matches

/**
 * 为条件渲染浮层提供退场动画窗口：
 * `open` 变 false 后保留挂载 `exitMs` 毫秒并标记 `closing = true`，`prefers-reduced-motion` 下直接卸载。
 */
export const usePresence = (open: boolean, exitMs = 160): { mounted: boolean; closing: boolean } => {
  const [mounted, setMounted] = useState(open)
  const [closing, setClosing] = useState(false)

  useEffect(() => {
    if (open) {
      setMounted(true)
      setClosing(false)
      return
    }
    if (!mounted) {
      return
    }
    if (prefersReducedMotion() || exitMs <= 0) {
      setMounted(false)
      setClosing(false)
      return
    }
    setClosing(true)
    const timer = window.setTimeout(() => {
      setMounted(false)
      setClosing(false)
    }, exitMs)
    return () => window.clearTimeout(timer)
  }, [open, mounted, exitMs])

  return { mounted, closing }
}
