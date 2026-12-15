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
  IconChevronLeft,
  IconCompose,
  IconSearch,
  IconX,
} from '../base/referenceIcons.js'

type SearchResult = {
  key: string
  sessionId: string
  title: string
  date: string
  snippet: string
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
  const index = compact.toLocaleLowerCase().indexOf(query.toLocaleLowerCase())
  if (index < 0) {
    return compact.slice(0, 44)
  }
  const start = Math.max(0, index - 16)
  const end = Math.min(compact.length, index + query.length + 30)
  return `${start > 0 ? '…' : ''}${compact.slice(start, end)}${end < compact.length ? '…' : ''}`
}

const searchSession = (session: Session, query: string): SearchResult[] => {
  const results: SearchResult[] = []
  const titleMatches = session.title.toLocaleLowerCase().includes(query.toLocaleLowerCase())
  let titleAdded = false
  for (const message of session.messages) {
    const text = messageText(message)
    if (!text) {
      continue
    }
    if (text.toLocaleLowerCase().includes(query.toLocaleLowerCase())) {
      results.push({
        key: `${session.id}:${message.id}`,
        sessionId: session.id,
        title: session.title || translate('untitledChat'),
        date: formatResultDate(message.createdAt),
        snippet: makeSnippet(text, query),
      })
    } else if (titleMatches && !titleAdded) {
      results.push({
        key: `${session.id}:title`,
        sessionId: session.id,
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
  const [results, setResults] = useState<SearchResult[]>([])
  const [loading, setLoading] = useState(false)

  useEffect(() => {
    if (!open) {
      setQuery('')
      setResults([])
    }
  }, [open])

  useEffect(() => {
    const trimmed = query.trim()
    if (!open || !trimmed) {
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
          .flatMap((session) => searchSession(session, trimmed))
        setResults(found.slice(0, 60))
        setLoading(false)
      })()
    }, 160)
    return () => {
      cancelled = true
      window.clearTimeout(timer)
    }
  }, [query, open, sessions])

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
      <div className={styles.results}>
        {loading ? <div className={styles.hint}>{t('conversationSearchLoading')}</div> : null}
        {!loading && query.trim() && visible.length === 0 ? (
          <div className={styles.hint}>{t('conversationSearchNoResult')}</div>
        ) : null}
        {visible.map((result) => (
          <button
            key={result.key}
            type="button"
            className={styles.result}
            onClick={() => {
              selectSession(result.sessionId)
              closeConversationSearch()
              closeMobileSider()
            }}
          >
            <span className={styles.resultIcon}>
              <IconCompose />
            </span>
            <span className={styles.resultMain}>
              <span className={styles.resultTitleRow}>
                <span className={styles.resultTitle}>{result.title}</span>
                <span className={styles.resultDate}>{result.date}</span>
              </span>
              <span className={styles.resultSnippet}>{result.snippet}</span>
            </span>
          </button>
        ))}
      </div>
    </div>
  )
}
