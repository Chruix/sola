import { useEffect, useLayoutEffect, useRef, useState, type RefObject } from 'react'
import { createPortal } from 'react-dom'
import { useTranslate } from '../../i18n/index.js'
import { getDraft, setDraftText } from '../../services/chat/drafts.js'
import styles from './SelectionToolbar.module.css'

type SelectionPopup = {
  x: number
  y: number
  below?: boolean
  text: string
}

/** 划词轻量浮动胶囊：在助手正文选中文本后提供「追问 / 解释 / 翻译」。 */
export const SelectionToolbar = ({
  containerRef,
  sessionId,
}: {
  containerRef: RefObject<HTMLDivElement | null>
  sessionId: string
}) => {
  const t = useTranslate()
  const [popup, setPopup] = useState<SelectionPopup | null>(null)
  const barRef = useRef<HTMLDivElement | null>(null)

  useEffect(() => {
    const updateSelection = () => {
      const selection = window.getSelection()
      const container = containerRef.current
      if (!selection || selection.isCollapsed || !container || selection.rangeCount === 0) {
        setPopup(null)
        return
      }
      const selectedText = selection.toString().trim()
      if (selectedText.length < 2 || selectedText.length > 1500) {
        setPopup(null)
        return
      }
      const range = selection.getRangeAt(0)
      const anchor = range.commonAncestorContainer
      const element = anchor instanceof Element ? anchor : anchor.parentElement
      const prose = element?.closest('.ds-assistant-message-main-content')
      if (!prose || !container.contains(prose)) {
        setPopup(null)
        return
      }
      const rect = range.getBoundingClientRect()
      if (rect.width === 0 && rect.height === 0) {
        setPopup(null)
        return
      }
      const safeHalf = Math.min(132, Math.max(80, window.innerWidth / 2 - 8))
      const x = Math.min(window.innerWidth - safeHalf, Math.max(safeHalf, rect.left + rect.width / 2))
      const below = rect.top < 112
      const y = below ? Math.min(window.innerHeight - 20, rect.bottom + 44) : rect.top - 8
      setPopup({ x, y, below, text: selectedText })
    }

    const onMouseUp = () => window.setTimeout(updateSelection, 10)
    const onKeyUp = () => window.setTimeout(updateSelection, 10)
    const onScroll = () => setPopup(null)
    document.addEventListener('mouseup', onMouseUp)
    document.addEventListener('keyup', onKeyUp)
    document.addEventListener('touchend', onMouseUp, { passive: true })
    containerRef.current?.addEventListener('scroll', onScroll, { passive: true })
    const containerEl = containerRef.current
    return () => {
      document.removeEventListener('mouseup', onMouseUp)
      document.removeEventListener('keyup', onKeyUp)
      document.removeEventListener('touchend', onMouseUp)
      containerEl?.removeEventListener('scroll', onScroll)
    }
  }, [containerRef])

  useLayoutEffect(() => {
    if (!popup || !barRef.current) {
      return
    }
    const half = barRef.current.offsetWidth / 2 + 12
    const maxX = Math.max(half, window.innerWidth - half)
    const clampedX = Math.min(maxX, Math.max(half, popup.x))
    if (Math.abs(clampedX - popup.x) > 0.5) {
      setPopup((prev) => (prev ? { ...prev, x: clampedX } : prev))
    }
  }, [popup])

  if (!popup) {
    return null
  }

  const applyAction = (prefix: string) => {
    const excerpt = popup.text.length > 260 ? `${popup.text.slice(0, 260)}…` : popup.text
    const next = `> ${excerpt.replace(/\n+/g, '\n> ')}\n\n${prefix}`
    const current = getDraft(sessionId).text.trim()
    setDraftText(sessionId, current ? `${current}\n\n${next}` : next)
    window.getSelection()?.removeAllRanges()
    setPopup(null)
    const textarea = document.querySelector<HTMLTextAreaElement>('textarea')
    textarea?.focus()
  }

  return createPortal(
    <div
      ref={barRef}
      className={styles.bar}
      style={{ left: `${popup.x}px`, top: `${popup.y}px` }}
      role="toolbar"
      aria-label={t('selectionAsk')}
      onMouseDown={(event) => event.preventDefault()}
    >
      <button type="button" className={styles.action} onClick={() => applyAction('')}>
        {t('selectionAsk')}
      </button>
      <button type="button" className={styles.action} onClick={() => applyAction('请详细解释这段内容：')}>
        {t('selectionExplain')}
      </button>
      <button type="button" className={styles.action} onClick={() => applyAction('请将这段内容翻译成简洁自然的中文（或英文）：')}>
        {t('selectionTranslate')}
      </button>
    </div>,
    document.body
  )
}
