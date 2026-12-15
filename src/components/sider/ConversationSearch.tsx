import clsx from 'clsx'
import { useEffect, useMemo, useState } from 'react'
import { translate, useTranslate } from '../../i18n/index.js'
import { loadSession } from '../../services/chat/db.js'
import { selectSession, useChatStore } from '../../services/chat/store.js'
import type { Message, Session, SessionSummary } from '../../services/chat/types.js'
import styles from './ConversationSearch.module.css'
import { closeConversationSearch, useConversationSearch } from './conversationSearchState.js'
import { closeMobileSider } from './mobileSiderState.js'
import { usePresence } from '../base/usePresence.js'
import {
  IconBookmark,
  IconChevronLeft,
  IconCompose,
  IconSearch,
  IconX,
} from '../base/referenceIcons.js'

type SearchResult = {
  key: string
  sessionId: string
  messageId?: string
  title: string
  date: string
  snippet: string
  bookmarked?: boolean
}

const messageText = (message: Message): string =>
  message.role === 'user'
    ? message.content
    : message.blocks
        .filter((block) => block.type === 'text')
        .map((block) => (block.type === 'text' ? block.text : ''))
        .join('\n')

const formatResultDate = (time: number): string => {
  const date = new Date(time)
  return `${date.getMonth() + 1}月${date.getDate()}日`
}

const makeSnippet = (text: string, query: string): string => {
  const compact = text.replace(/\s+/g, ' ').trim()
  const index = query ? compact.toLocaleLowerCase().indexOf(query.toLocaleLowerCase()) : -1
  if (index < 0) {
    return compact.slice(0, 60)
  }
  const start = Math.max(0, index - 16)
  const end = Math.min(compact.length, index + query.length + 34)
  return `${start > 0 ? '…' : ''}${compact.slice(start, end)}${end < compact.length ? '…' : ''}`
}

const HighlightText = ({ text, query }: { text: string; query: string }) => {
  const q = query.trim()
  if (!q) {
    return <>{text}</>
  }
  const lower = text.toLocaleLowerCase()
  const target = q.toLocaleLowerCase()
  const idx = lower.indexOf(target)
  if (idx < 0) {
    return <>{text}</>
  }
  return (
    <>
      {text.slice(0, idx)}
      <mark className={styles.mark}>{text.slice(idx, idx + q.length)}</mark>
      {text.slice(idx + q.length)}
    </>
  )
}

const searchSession = (
  session: Session,
  query: string,
  bookmarksOnly: boolean
): SearchResult[] => {
  const results: SearchResult[] = []
  const q = query.trim().toLocaleLowerCase()
  if (bookmarksOnly) {
    for (const message of session.messages) {
      if (message.role !== 'assistant' || !message.bookmarked) {
        continue
      }
      const text = messageText(message)
      if (!q || text.toLocaleLowerCase().includes(q) || session.title.toLocaleLowerCase().includes(q)) {
        results.push({
          key: `${session.id}:${message.id}`,
          sessionId: session.id,
          messageId: message.id,
          title: session.title || translate('untitledChat'),
          date: formatResultDate(message.createdAt),
          snippet: makeSnippet(text, query),
          bookmarked: true,
        })
      }
    }
    return results
  }
  const titleMatches = session.title.toLocaleLowerCase().includes(q)
  let titleAdded = false
  for (const message of session.messages) {
    const text = messageText(message)
    if (!text) {
      continue
    }
    if (text.toLocaleLowerCase().includes(q)) {
      results.push({
        key: `${session.id}:${message.id}`,
        sessionId: session.id,
        messageId: message.id,
        title: session.title || translate('untitledChat'),
        date: formatResultDate(message.createdAt),
        snippet: makeSnippet(text, query),
        bookmarked: message.role === 'assistant' && message.bookmarked,
      })
    } else if (titleMatches && !titleAdded) {
      results.push({
        key: `${session.id}:title`,
        sessionId: session.id,
        messageId: message.id,
        title: session.title || translate('untitledChat'),
        date: formatResultDate(session.updatedAt),
        snippet: makeSnippet(text, query),
      })
    }
    if (titleMatches) {
      titleAdded = true
    }
  }
  if (results.length === 0 && titleMatches) {
    results.push({
      key: `${session.id}:title`,
      sessionId: session.id,
      title: session.title || translate('untitledChat'),
      date: formatResultDate(session.updatedAt),
      snippet: '',
    })
  }
  return results
}

export const ConversationSearch = () => {
  const t = useTranslate()
  const open = useConversationSearch((state) => state.open)
  const sessions = useChatStore((state) => state.sessions)
  const [query, setQuery] = useState('')
  const [mode, setMode] = useState<'all' | 'bookmarks'>('all')
  const [results, setResults] = useState<SearchResult[]>([])
  const [loading, setLoading] = useState(false)

  useEffect(() => {
    if (!open) {
      setQuery('')
      setMode('all')
      setResults([])
    }
  }, [open])

  useEffect(() => {
    const trimmed = query.trim()
    if (!open || (mode === 'all' && !trimmed)) {
      setResults([])
      setLoading(false)
      return
    }
    let cancelled = false
    setLoading(true)
    const timer = window.setTimeout(() => {
      void (async () => {
        const loaded = await Promise.all(
          sessions.map(async (summary: SessionSummary) => {
            const cached = useChatStore.getState().sessionCache[summary.id]
            return cached ?? (await loadSession(summary.id))
          })
        )
        if (cancelled) {
          return
        }
        const found = loaded
          .filter((session): session is Session => Boolean(session))
          .flatMap((session) => searchSession(session, trimmed, mode === 'bookmarks'))
        setResults(found.slice(0, 60))
        setLoading(false)
      })()
    }, 120)
    return () => {
      cancelled = true
      window.clearTimeout(timer)
    }
  }, [query, mode, open, sessions])

  const visible = useMemo(() => results, [results])
  const { mounted, closing } = usePresence(open, 180)
  if (!mounted) {
    return null
  }

  return (
    <div
      className={styles.root}
      data-closing={closing ? 'true' : undefined}
      aria-hidden={closing || undefined}
      role="dialog"
      aria-label={t('searchConversations')}
    >
      <div className={styles.header}>
        <button
          type="button"
          className={styles.back}
          aria-label={t('close')}
          onClick={closeConversationSearch}
        >
          <IconChevronLeft />
        </button>
        <div className={styles.searchBox}>
          <span className={styles.searchIcon}>
            <IconSearch />
          </span>
          <input
            className={styles.input}
            autoFocus
            value={query}
            placeholder={t('searchConversations')}
            onChange={(event) => setQuery(event.target.value)}
          />
          {query ? (
            <button
              type="button"
              className={styles.clear}
              aria-label={t('close')}
              onClick={() => setQuery('')}
            >
              <IconX />
            </button>
          ) : null}
        </div>
      </div>
      <div className={styles.filterRow} role="tablist" aria-label={t('searchConversations')}>
        <button
          type="button"
          role="tab"
          aria-selected={mode === 'all'}
          className={clsx(styles.filterChip, mode === 'all' && styles.filterChipActive)}
          onClick={() => setMode('all')}
        >
          <span>{t('searchFilterAll')}</span>
        </button>
        <button
          type="button"
          role="tab"
          aria-selected={mode === 'bookmarks'}
          className={clsx(styles.filterChip, mode === 'bookmarks' && styles.filterChipActive)}
          onClick={() => setMode('bookmarks')}
        >
          <IconBookmark width={14} height={14} />
          <span>{t('searchFilterBookmarks')}</span>
        </button>
      </div>
      <div className={styles.results}>
        {loading ? <div className={styles.hint}>{t('conversationSearchLoading')}</div> : null}
        {!loading && mode === 'all' && query.trim() && visible.length === 0 ? (
          <div className={styles.hint}>{t('conversationSearchNoResult')}</div>
        ) : null}
        {!loading && mode === 'bookmarks' && visible.length === 0 ? (
          <div className={styles.hint}>{t('searchNoBookmarks')}</div>
        ) : null}
        {visible.map((result) => (
          <button
            key={result.key}
            type="button"
            className={styles.result}
            onClick={() => {
              selectSession(result.sessionId, result.messageId)
              closeConversationSearch()
              closeMobileSider()
            }}
          >
            <span className={styles.resultIcon}>
              {result.bookmarked ? <IconBookmark /> : <IconCompose />}
            </span>
            <span className={styles.resultMain}>
              <span className={styles.resultTitleRow}>
                <span className={styles.resultTitle}>
                  <HighlightText text={result.title} query={query} />
                </span>
                <span className={styles.resultDate}>{result.date}</span>
              </span>
              <span className={styles.resultSnippet}>
                <HighlightText text={result.snippet} query={query} />
              </span>
            </span>
          </button>
        ))}
      </div>
    </div>
  )
}
