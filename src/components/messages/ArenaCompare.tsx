import clsx from 'clsx'
import { useState, type ReactNode } from 'react'
import { useTranslate } from '../../i18n/index.js'
import type { AssistantMessage as AssistantMessageType } from '../../services/chat/types.js'
import { Button } from '../base/Button.js'
import { showToast } from '../base/toastState.js'
import styles from './ArenaCompare.module.css'

/** 双模型并排对比容器：桌面端左右分栏，移动端胶囊切换，选定后收敛到单一主分支。 */
export const ArenaCompare = ({
  replyA,
  replyB,
  nodeA,
  nodeB,
  busy,
  onChoose,
}: {
  replyA: AssistantMessageType
  replyB: AssistantMessageType
  nodeA: ReactNode
  nodeB: ReactNode
  busy: boolean
  onChoose: (winnerId: string) => void
}) => {
  const t = useTranslate()
  const [mobileIndex, setMobileIndex] = useState<0 | 1>(0)
  const items = [
    { reply: replyA, node: nodeA, index: 0 as const },
    { reply: replyB, node: nodeB, index: 1 as const },
  ]
  const canPick =
    !busy &&
    (replyA.status === 'done' || replyA.status === 'stopped' || replyA.status === 'error') &&
    (replyB.status === 'done' || replyB.status === 'stopped' || replyB.status === 'error')

  return (
    <div className={styles.arena}>
      <div className={styles.mobileTabs} role="tablist" aria-label={t('compareModels')}>
        {items.map(({ reply, index }) => (
          <button
            key={reply.id}
            type="button"
            role="tab"
            aria-selected={mobileIndex === index}
            className={clsx(styles.mobileTab, mobileIndex === index && styles.mobileTabActive)}
            onClick={() => setMobileIndex(index)}
          >
            {reply.model ?? `Model ${index === 0 ? 'A' : 'B'}`}
          </button>
        ))}
      </div>
      <div className={styles.grid}>
        {items.map(({ reply, node, index }) => (
          <div
            key={reply.id}
            className={clsx(styles.pane, mobileIndex !== index && styles.paneHiddenMobile)}
          >
            <div className={styles.paneHeader}>
              <span className={styles.modelName}>
                {reply.model}
                {reply.apiName ? ` · ${reply.apiName}` : ''}
              </span>
            </div>
            <div className={styles.paneBody}>{node}</div>
            {canPick ? (
              <div className={styles.paneFooter}>
                <Button
                  variant="outlined"
                  size="s"
                  onClick={() => {
                    onChoose(reply.id)
                    showToast({ key: 'compareWinnerPicked' })
                  }}
                >
                  {t('comparePickWinner')}
                </Button>
              </div>
            ) : null}
          </div>
        ))}
      </div>
    </div>
  )
}
