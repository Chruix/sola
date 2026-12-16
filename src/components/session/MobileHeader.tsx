import clsx from 'clsx'
import { IconButton } from '../base/IconButton.js'
import {
  IconCompose,
  IconGhost,
  IconMenu,
  IconSliders,
  IconSpeaker,
  IconSpeakerMuted,
  IconVoiceBars,
} from '../base/referenceIcons.js'
import { useTranslate } from '../../i18n/index.js'
import { newChat } from '../../services/chat/store.js'
import { setAutoRead, useSettings } from '../../services/settings.js'
import { showToast } from '../base/toastState.js'
import { isNativeIOSShell } from '../../services/nativeBridge.js'
import { openMobileSider } from '../sider/mobileSiderState.js'
import { useComposerUi } from '../chatInput/composerUiState.js'
import { ensureApiKey, openSettings } from '../settings/settingsDialogState.js'
import styles from './MobileHeader.module.css'

/** 移动端顶栏：对齐 ChatGPT iOS — 左侧圆形菜单，右侧按语音/欢迎/会话切换单圆钮或双图标玻璃胶囊。 */
export const MobileHeader = ({ empty = false }: { empty?: boolean }) => {
  const t = useTranslate()
  const autoRead = useSettings((state) => state.autoRead)
  const voiceMode = useComposerUi((state) => state.voiceMode)
  const setVoiceMode = useComposerUi((state) => state.setVoiceMode)
  const ephemeralMode = useComposerUi((state) => state.ephemeralMode)
  const setEphemeralMode = useComposerUi((state) => state.setEphemeralMode)
  if (isNativeIOSShell()) {
    return null
  }
  const autoReadButton = (
    <IconButton
      className={styles.actionButton}
      size="m"
      tone="primary"
      icon={autoRead ? <IconSpeaker /> : <IconSpeakerMuted />}
      aria-label={autoRead ? t('autoReadOff') : t('autoReadOn')}
      aria-pressed={autoRead}
      onClick={() => {
        const next = !autoRead
        setAutoRead(next)
        showToast({ key: next ? 'autoReadEnabled' : 'autoReadDisabled' })
      }}
    />
  )
  return (
    <div className={styles.header}>
      <IconButton
        className={clsx(styles.circleButton, styles.menuButton)}
        size="xl"
        tone="primary"
        icon={<IconMenu />}
        aria-label={t('expandSiderbarButton')}
        onClick={openMobileSider}
      />
      <div className={styles.spacer} />
      {voiceMode ? (
        <IconButton
          className={styles.circleButton}
          size="xl"
          tone="primary"
          icon={<IconSliders />}
          aria-label={t('voiceSettings')}
          onClick={() => openSettings('general', 'voice')}
        />
      ) : empty ? (
        <div className={styles.actions}>
          <IconButton
            className={styles.actionButton}
            size="m"
            tone="primary"
            icon={<IconVoiceBars />}
            aria-label={t('startVoiceConversation')}
            onClick={() => {
              if (ensureApiKey()) {
                setVoiceMode(true)
              }
            }}
          />
          <IconButton
            className={clsx(styles.actionButton, ephemeralMode && styles.actionActive)}
            size="m"
            tone="primary"
            icon={<IconGhost />}
            aria-label={ephemeralMode ? t('ghostChatDisable') : t('ghostChatEnable')}
            aria-pressed={ephemeralMode}
            onClick={() => setEphemeralMode(!ephemeralMode)}
          />
        </div>
      ) : (
        <div className={styles.actions}>
          {autoReadButton}
          <IconButton
            className={styles.actionButton}
            size="m"
            tone="primary"
            icon={<IconCompose />}
            aria-label={t('newChat')}
            onClick={newChat}
          />
        </div>
      )}
    </div>
  )
}
