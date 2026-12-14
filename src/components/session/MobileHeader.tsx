import clsx from 'clsx'
import { IconMenuOutline20, IconNewChatOutline20 } from '../base/icons.js'
import { useTranslate } from '../../i18n/index.js'
import { newChat } from '../../services/chat/store.js'
import { setAutoRead, useSettings } from '../../services/settings.js'
import { IconButton } from '../base/IconButton.js'
import { showToast } from '../base/toastState.js'
import { openMobileSider } from '../sider/mobileSiderState.js'
import styles from './MobileHeader.module.css'

/** 官方 App 同款自动朗读开关图标：喇叭带声波，关闭时加斜杠。 */
const AutoReadIcon = ({ off }: { off: boolean }) => (
  <svg width="22" height="22" viewBox="0 0 24 24" fill="none" aria-hidden="true">
    <path
      d="M11 5 6.5 8.7H3.5v6.6h3L11 19V5Z"
      stroke="currentColor"
      strokeWidth="1.8"
      strokeLinecap="round"
      strokeLinejoin="round"
    />
    {off ? (
      <path d="m3.5 3.5 17 17" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" />
    ) : (
      <>
        <path
          d="M15.2 8.5a5 5 0 0 1 0 7"
          stroke="currentColor"
          strokeWidth="1.8"
          strokeLinecap="round"
        />
        <path
          d="M18 6a8.4 8.4 0 0 1 0 12"
          stroke="currentColor"
          strokeWidth="1.8"
          strokeLinecap="round"
        />
      </>
    )}
  </svg>
)

/** 移动端顶栏：左侧圆形菜单，右侧「自动朗读 + 开启新对话」胶囊。 */
export const MobileHeader = ({ title }: { title?: string }) => {
  const t = useTranslate()
  const autoRead = useSettings((state) => state.autoRead)
  return (
    <div className={styles.header}>
      <IconButton
        className={clsx(styles.circleButton, styles.menuButton)}
        size="xl"
        tone="primary"
        icon={<IconMenuOutline20 />}
        aria-label={t('expandSiderbarButton')}
        onClick={openMobileSider}
      />
      {title === undefined ? <div className={styles.spacer} /> : <div className={styles.title}>{title}</div>}
      <div className={styles.actions}>
        <IconButton
          className={styles.actionButton}
          size="xl"
          tone="primary"
          icon={<AutoReadIcon off={!autoRead} />}
          aria-label={autoRead ? t('autoReadOff') : t('autoReadOn')}
          aria-pressed={autoRead}
          onClick={() => {
            const next = !autoRead
            setAutoRead(next)
            showToast({ key: next ? 'autoReadEnabled' : 'autoReadDisabled' })
          }}
        />
        <IconButton
          className={styles.actionButton}
          size="xl"
          tone="primary"
          icon={<IconNewChatOutline20 />}
          aria-label={t('newChat')}
          onClick={newChat}
        />
      </div>
    </div>
  )
}
