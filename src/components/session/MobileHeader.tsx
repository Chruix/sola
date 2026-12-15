import clsx from 'clsx'
import { IconButton } from '../base/IconButton.js'
import { LottieAutoPlayIcon } from '../base/OfficialLottie.js'
import { IconCompose, IconMenu } from '../base/referenceIcons.js'
import { autoPlayOffAnimation, autoPlayOnAnimation } from '../base/officialLotties.js'
import { useTranslate } from '../../i18n/index.js'
import { newChat } from '../../services/chat/store.js'
import { setAutoRead, useSettings } from '../../services/settings.js'
import { showToast } from '../base/toastState.js'
import { isNativeIOSShell } from '../../services/nativeBridge.js'
import { openMobileSider } from '../sider/mobileSiderState.js'
import { useComposerUi } from '../chatInput/composerUiState.js'
import { ensureApiKey } from '../settings/settingsDialogState.js'
import styles from './MobileHeader.module.css'

/** 移动端顶栏：直接翻译 ChatGPTView 的 topBar。空白态为圆形菜单 + 分段胶囊 + 圆形操作；会话态为圆形菜单 + 操作胶囊。 */
export const MobileHeader = ({ empty = false }: { empty?: boolean }) => {
  const t = useTranslate()
  const autoRead = useSettings((state) => state.autoRead)
  const voiceMode = useComposerUi((state) => state.voiceMode)
  const setVoiceMode = useComposerUi((state) => state.setVoiceMode)
  if (isNativeIOSShell()) {
    return null
  }
  const autoReadButton = (
    <IconButton
      className={clsx(styles.actionButton, empty && styles.circleButton)}
      size="m"
      tone="primary"
      icon={
        <LottieAutoPlayIcon
          enabled={autoRead}
          onAnimation={autoPlayOnAnimation}
          offAnimation={autoPlayOffAnimation}
          size={21}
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
  )
  return (
    <div className={clsx(styles.header, empty && styles.emptyHeader)}>
      <IconButton
        className={clsx(styles.circleButton, styles.menuButton)}
        size="xl"
        tone="primary"
        icon={<IconMenu />}
        aria-label={t('expandSiderbarButton')}
        onClick={openMobileSider}
      />
      {empty ? (
        <>
          <div className={styles.modeSwitch} role="tablist" aria-label={t('composerModeLabel')}>
            <button
              type="button"
              role="tab"
              aria-selected={!voiceMode}
              className={clsx(styles.modeTab, !voiceMode && styles.modeTabActive)}
              onClick={() => setVoiceMode(false)}
            >
              {t('composerModeChat')}
            </button>
            <button
              type="button"
              role="tab"
              aria-selected={voiceMode}
              className={clsx(styles.modeTab, voiceMode && styles.modeTabActive)}
              onClick={() => {
                if (voiceMode || ensureApiKey()) {
                  setVoiceMode(true)
                }
              }}
            >
              {t('composerModeVoice')}
            </button>
          </div>
          <div className={styles.rightSlot}>{autoReadButton}</div>
        </>
      ) : (
        <>
          <div className={styles.spacer} />
          <div className={styles.actions}>
            <IconButton
              className={styles.actionButton}
              size="m"
              tone="primary"
              icon={<IconCompose />}
              aria-label={t('newChat')}
              onClick={newChat}
            />
            {autoReadButton}
          </div>
        </>
      )}
    </div>
  )
}
