import clsx from 'clsx'
import { IconButton } from '../base/IconButton.js'
import { LottieAutoPlayIcon } from '../base/OfficialLottie.js'
import {
  NativeIconic_menu_outline_24,
  NativeIconic_new_chat_outline_24,
} from '../base/officialNativeIcons.js'
import { autoPlayOffAnimation, autoPlayOnAnimation } from '../base/officialLotties.js'
import { useTranslate } from '../../i18n/index.js'
import { newChat } from '../../services/chat/store.js'
import { setAutoRead, useSettings } from '../../services/settings.js'
import { showToast } from '../base/toastState.js'
import { isNativeIOSShell } from '../../services/nativeBridge.js'
import { openMobileSider } from '../sider/mobileSiderState.js'
import styles from './MobileHeader.module.css'

/** 移动端顶栏：左侧圆形菜单，右侧「自动朗读 + 开启新对话」胶囊。 */
export const MobileHeader = ({ title }: { title?: string }) => {
  const t = useTranslate()
  const autoRead = useSettings((state) => state.autoRead)
  if (isNativeIOSShell()) {
    return null
  }
  return (
    <div className={styles.header}>
      <IconButton
        className={clsx(styles.circleButton, styles.menuButton)}
        size="xl"
        tone="primary"
        icon={<NativeIconic_menu_outline_24 />}
        aria-label={t('expandSiderbarButton')}
        onClick={openMobileSider}
      />
      {title === undefined ? <div className={styles.spacer} /> : <div className={styles.title}>{title}</div>}
      <div className={styles.actions}>
        <IconButton
          className={styles.actionButton}
          size="xl"
          tone="primary"
          icon={
            <LottieAutoPlayIcon
              enabled={autoRead}
              onAnimation={autoPlayOnAnimation}
              offAnimation={autoPlayOffAnimation}
              size={24}
            />
          }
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
          icon={<NativeIconic_new_chat_outline_24 />}
          aria-label={t('newChat')}
          onClick={newChat}
        />
      </div>
    </div>
  )
}