import clsx from 'clsx'
import { useRef } from 'react'
import { useTranslate } from '../../i18n/index.js'
import { IconToastError16 } from './icons.js'
import { usePresence } from './usePresence.js'
import { useToast } from './toastState.js'
import styles from './Toast.module.css'

export const Toast = () => {
  const t = useTranslate()
  const { id, message } = useToast()
  const { mounted, closing } = usePresence(Boolean(message), 150)
  const lastRef = useRef({ id, message })
  if (message) {
    lastRef.current = { id, message }
  }
  const active = message ?? lastRef.current.message
  const activeId = message ? id : lastRef.current.id
  if (!mounted || !active) {
    return null
  }
  if (typeof active === 'string') {
    return (
      <div
        key={activeId}
        className={styles.toast}
        data-closing={closing ? 'true' : undefined}
        role="status"
      >
        {active}
      </div>
    )
  }
  const error = active.type === 'error'
  return (
    <div
      key={activeId}
      className={clsx(styles.toast, error && styles.error)}
      data-closing={closing ? 'true' : undefined}
      role="status"
    >
      {error ? (
        <span className={styles.icon}>
          <IconToastError16 />
        </span>
      ) : null}
      <span className={styles.content}>
        {t(active.key, active.params)}
        {active.link ? (
          <a className={styles.link} href={active.link.href} target="_blank" rel="noreferrer">
            {t(active.link.key)}
          </a>
        ) : null}
      </span>
    </div>
  )
}
