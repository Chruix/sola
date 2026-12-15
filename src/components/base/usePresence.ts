import { useEffect, useState } from 'react'

const prefersReducedMotion = () =>
  typeof window !== 'undefined' && window.matchMedia('(prefers-reduced-motion: reduce)').matches

/**
 * 为条件渲染浮层提供退场动画窗口：
 * `open` 变 false 后保留挂载 `exitMs` 毫秒并标记 `closing = true`，`prefers-reduced-motion` 下直接卸载。
 */
export const usePresence = (open: boolean, exitMs = 160): { mounted: boolean; closing: boolean } => {
  const [stayingMounted, setStayingMounted] = useState(open)
  const reduced = prefersReducedMotion() || exitMs <= 0

  useEffect(() => {
    if (open) {
      setStayingMounted(true)
      return
    }
    if (!stayingMounted) {
      return
    }
    if (reduced) {
      setStayingMounted(false)
      return
    }
    const timer = window.setTimeout(() => {
      setStayingMounted(false)
    }, exitMs)
    return () => window.clearTimeout(timer)
  }, [open, stayingMounted, exitMs, reduced])

  const mounted = open || (!reduced && stayingMounted)
  const closing = !open && mounted

  return { mounted, closing }
}
