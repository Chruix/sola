import clsx from 'clsx'
import { useCallback, useEffect, useLayoutEffect, useMemo, useRef, useState } from 'react'
import { useIsMobile } from '../../app/viewport.js'
import { useTranslate } from '../../i18n/index.js'
import { IconArrowDown } from '../base/referenceIcons.js'
import {
  buildMessageVersions,
  getVisibleMessages,
  type MessageVersions,
} from '../../services/chat/branches.js'
import {
  chooseArenaReply,
  clearJumpMessage,
  selectMessageVersion,
  useChatStore,
} from '../../services/chat/store.js'
import type { AssistantMessage as AssistantMessageType, Session } from '../../services/chat/types.js'
import { closeSearchPanel } from '../search/searchPanelState.js'
import { ArenaCompare } from './ArenaCompare.js'
import { AssistantMessage } from './AssistantMessage.js'
import { ScrollToBottomContext } from './scrollContext.js'
import { SelectionToolbar } from './SelectionToolbar.js'
import { UserMessage } from './UserMessage.js'
import type { Message } from '../../services/chat/types.js'

/**
 * 会话共用可重试的附件上传失败入口，覆盖当前提问与历史消息中的附件。
 * 点击后按失败的回答重新补传附件并请求。
 */
const getUploadRetryId = (messages: Message[], streaming: boolean) => {
  const last = messages.at(-1)
  return !streaming &&
    last?.role === 'assistant' &&
    last.status === 'error' &&
    last.error?.kind === 'upload' &&
    last.error.retryable
    ? last.id
    : null
}
import styles from './MessageList.module.css'

/** 距底部小于该值时视为在底部，流式内容增长时跟随 */
const STICKY_THRESHOLD = 40
const SCROLL_BUTTON_THRESHOLD = 160
const EMPTY_VERSIONS: MessageVersions = { ids: [], index: -1 }

export const MessageList = ({
  session,
  streaming,
  footer,
}: {
  session: Session
  streaming: boolean
  footer: React.ReactNode
}) => {
  const t = useTranslate()
  const isMobile = useIsMobile()
  const scrollRef = useRef<HTMLDivElement>(null)
  const contentRef = useRef<HTMLDivElement>(null)
  const stickyRef = useRef(true)
  const scrollTopRef = useRef(0)
  const [showScrollBottom, setShowScrollBottom] = useState(false)
  const [highlightedId, setHighlightedId] = useState<string | null>(null)
  const jumpMessageId = useChatStore((state) => state.jumpMessageId)
  const restoreScrollRef = useRef<{ messageId: string; top: number } | null>(null)
  const messages = getVisibleMessages(session)
  const [previousVersions, setPreviousVersions] = useState(() =>
    buildMessageVersions(session, new Map())
  )
  const versions = useMemo(
    () => buildMessageVersions(session, previousVersions),
    [session, previousVersions]
  )
  if (versions !== previousVersions) {
    setPreviousVersions(versions)
  }
  const lastMessageId = messages.at(-1)?.id
  const scrollToBottom = useCallback(() => {
    const el = scrollRef.current
    if (el && stickyRef.current) {
      el.scrollTop = el.scrollHeight
      scrollTopRef.current = el.scrollTop
      setShowScrollBottom(false)
    }
  }, [])

  // 内容、键盘和输入框高度变化时，继续遵循当前跟随状态。
  useLayoutEffect(() => {
    const content = contentRef.current
    const scroll = scrollRef.current
    if (!content || !scroll) {
      return
    }
    const observer = new ResizeObserver(scrollToBottom)
    observer.observe(content)
    observer.observe(scroll)
    return () => observer.disconnect()
  }, [isMobile, scrollToBottom])

  // 切换版本后将选择器留在原位置，避免回答长短变化导致操作区跳出视口。
  useLayoutEffect(() => {
    const anchor = restoreScrollRef.current
    const scroll = scrollRef.current
    if (anchor && scroll) {
      const switcher = scroll.querySelector<HTMLElement>(
        `[data-message-version="${CSS.escape(anchor.messageId)}"]`
      )
      if (switcher) {
        scroll.scrollTop += switcher.getBoundingClientRect().top - anchor.top
      }
      restoreScrollRef.current = null
      return
    }
    stickyRef.current = true
    scrollToBottom()
  }, [session.id, lastMessageId, scrollToBottom])

  useEffect(closeSearchPanel, [session.id, lastMessageId])

  useEffect(() => {
    if (!jumpMessageId) {
      return
    }
    const target = scrollRef.current?.querySelector<HTMLElement>(
      `[data-message-id="${CSS.escape(jumpMessageId)}"]`
    )
    if (!target) {
      return
    }
    stickyRef.current = false
    target.scrollIntoView({ behavior: 'smooth', block: 'center' })
    setHighlightedId(jumpMessageId)
    clearJumpMessage()
    const timer = window.setTimeout(() => setHighlightedId(null), 1600)
    return () => window.clearTimeout(timer)
  }, [jumpMessageId, session.id, messages.length])

  const selectVersion = useCallback(
    (messageId: string, anchorTop: number) => {
      if (streaming) {
        return
      }
      restoreScrollRef.current = { messageId, top: anchorTop }
      stickyRef.current = false
      closeSearchPanel()
      selectMessageVersion(session.id, messageId)
    },
    [session.id, streaming]
  )

  // 跨移动端断点时切换滚动层，并保持输入框及当前阅读位置。
  useLayoutEffect(() => {
    const el = scrollRef.current
    if (!el) {
      return
    }
    if (stickyRef.current) {
      scrollToBottom()
    } else {
      el.scrollTop = scrollTopRef.current
    }
    const onScroll = () => {
      const distance = el.scrollHeight - el.scrollTop - el.clientHeight
      const nearBottom = distance < STICKY_THRESHOLD
      // 仅在用户向上滚动时停止跟随底部，布局或内容增高时保持跟随状态。
      if (nearBottom) {
        stickyRef.current = true
      } else if (el.scrollTop < scrollTopRef.current) {
        stickyRef.current = false
      }
      setShowScrollBottom(distance > SCROLL_BUTTON_THRESHOLD)
      scrollTopRef.current = el.scrollTop
    }
    el.addEventListener('scroll', onScroll, { passive: true })
    return () => el.removeEventListener('scroll', onScroll)
  }, [isMobile, scrollToBottom])

  const lastIndex = messages.length - 1
  const uploadRetryId = getUploadRetryId(messages, streaming)
  return (
    <ScrollToBottomContext.Provider value={scrollToBottom}>
      <div ref={isMobile ? undefined : scrollRef} className={styles.container}>
        <div ref={isMobile ? scrollRef : undefined} className={styles.scroll}>
          <div ref={contentRef} className={styles.column}>
            {session.compactedSummary?.text ? (
              <div className={styles.compactedBanner}>
                {t('compactedBanner', { count: session.compactedSummary.text.length })}
              </div>
            ) : null}
            {messages.map((message, index) => {
              if (message.role === 'user') {
                return (
                  <div
                    key={message.id}
                    data-message-id={message.id}
                    className={highlightedId === message.id ? styles.highlighted : undefined}
                  >
                    <UserMessage
                      sessionId={session.id}
                      message={message}
                      retryUploadId={uploadRetryId}
                      isFirst={index === 0}
                      isLast={index === lastIndex || index === lastIndex - 1}
                      busy={streaming}
                      versions={versions.get(message.id) ?? EMPTY_VERSIONS}
                      onSelectVersion={selectVersion}
                    />
                  </div>
                )
              }
              const prev = messages[index - 1]
              const questionText = prev?.role === 'user' ? prev.content : ''
              if (message.arenaPairId && !message.arenaResolved) {
                const arenaPair = session.messages.filter(
                  (m): m is AssistantMessageType =>
                    m.role === 'assistant' && m.arenaPairId === message.arenaPairId
                )
                if (arenaPair.length === 2) {
                  const [replyA, replyB] = arenaPair
                  const renderPane = (reply: AssistantMessageType) => (
                    <AssistantMessage
                      sessionId={session.id}
                      message={reply}
                      questionText={questionText}
                      isLast={false}
                      streaming={
                        streaming && (reply.status === 'pending' || reply.status === 'streaming')
                      }
                      busy={streaming}
                      versions={EMPTY_VERSIONS}
                      hideModelMeta
                      onSelectVersion={selectVersion}
                    />
                  )
                  return (
                    <div
                      key={message.id}
                      data-message-id={message.id}
                      className={highlightedId === message.id ? styles.highlighted : undefined}
                    >
                      <ArenaCompare
                        replyA={replyA}
                        replyB={replyB}
                        nodeA={renderPane(replyA)}
                        nodeB={renderPane(replyB)}
                        busy={streaming}
                        onChoose={(winnerId) => chooseArenaReply(session.id, winnerId)}
                      />
                    </div>
                  )
                }
              }
              return (
                <div
                  key={message.id}
                  data-message-id={message.id}
                  className={highlightedId === message.id ? styles.highlighted : undefined}
                >
                  <AssistantMessage
                    sessionId={session.id}
                    message={message}
                    questionText={questionText}
                    isLast={index === lastIndex}
                    streaming={streaming && index === lastIndex}
                    busy={streaming}
                    versions={versions.get(message.id) ?? EMPTY_VERSIONS}
                    onSelectVersion={selectVersion}
                  />
                </div>
              )
            })}
          </div>
          <SelectionToolbar containerRef={scrollRef} sessionId={session.id} />
        </div>
        <button
          type="button"
          className={clsx(styles.scrollBottomButton, showScrollBottom && styles.scrollBottomVisible)}
          aria-label={t('scrollToBottom')}
          tabIndex={showScrollBottom ? 0 : -1}
          onClick={() => {
            stickyRef.current = true
            setShowScrollBottom(false)
            scrollRef.current?.scrollTo({
              top: scrollRef.current.scrollHeight,
              behavior: 'smooth',
            })
          }}
        >
          <IconArrowDown />
        </button>
        {footer}
      </div>
    </ScrollToBottomContext.Provider>
  )
}
