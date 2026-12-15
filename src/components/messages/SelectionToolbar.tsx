import { useEffect, useState, type RefObject } from 'react'
import { createPortal } from 'react-dom'
import { useTranslate } from '../../i18n/index.js'
import { getDraft, setDraftText } from '../../services/chat/drafts.js'
import styles from './SelectionToolbar.module.css'

type SelectionPopup = {
  x: number
  y: number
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
      const x = Math.min(window.innerWidth - 110, Math.max(110, rect.left + rect.width / 2))
      const y = Math.max(60, rect.top - 8)
      setPopup({ x, y, text: selectedText })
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
