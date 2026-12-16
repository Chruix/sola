import clsx from 'clsx'
import { useIsMobile } from '../../app/viewport.js'
import { useTranslate } from '../../i18n/index.js'
import { IconGhost } from '../base/referenceIcons.js'
import { VoiceOrb } from '../base/VoiceOrb.js'
import { ChatInput } from '../chatInput/ChatInput.js'
import { useComposerUi } from '../chatInput/composerUiState.js'
import { MobileHeader } from './MobileHeader.js'
import styles from './Welcome.module.css'

/** 新对话：平时极简空白态 + VoiceOrb；移动端进入语音模式后全屏聚焦放大云球 */
export const Welcome = () => {
  const t = useTranslate()
  const isMobile = useIsMobile()
  const voiceMode = useComposerUi((state) => state.voiceMode)
  const voiceEnergy = useComposerUi((state) => state.voiceEnergy)
  const ephemeralMode = useComposerUi((state) => state.ephemeralMode)
  const setEphemeralMode = useComposerUi((state) => state.setEphemeralMode)
  const immersiveVoice = isMobile && voiceMode
  return (
    <div className={styles.container}>
      {isMobile ? (
        <MobileHeader empty />
      ) : (
        <div className={styles.topActions}>
          <button
            type="button"
            className={clsx(styles.ghostToggle, ephemeralMode && styles.ghostToggleActive)}
            aria-label={ephemeralMode ? t('ghostChatDisable') : t('ghostChatEnable')}
            aria-pressed={ephemeralMode}
            onClick={() => setEphemeralMode(!ephemeralMode)}
          >
            <IconGhost width={16} height={16} />
            <span>{t('ghostChat')}</span>
          </button>
        </div>
      )}
      <div className={styles.welcome}>
        <div className={clsx(styles.intro, immersiveVoice && styles.introVoice)}>
          <VoiceOrb size={immersiveVoice ? 168 : 96} energy={voiceEnergy} />
          {immersiveVoice ? null : (
            <>
              <h1 className={styles.greeting}>{t('welcomeMessageChat250808')}</h1>
              <p className={styles.hint}>{t('welcomeHint')}</p>
              {ephemeralMode ? (
                <div className={styles.ghostBanner} role="status">
                  <IconGhost width={14} height={14} />
                  <span>{t('ghostChatBanner')}</span>
                </div>
              ) : null}
            </>
          )}
        </div>
        <ChatInput sessionId={null} />
      </div>
    </div>
  )
}
