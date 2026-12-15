import { useIsMobile } from '../../app/viewport.js'
import { useTranslate } from '../../i18n/index.js'
import { VoiceOrb } from '../base/VoiceOrb.js'
import { ChatInput } from '../chatInput/ChatInput.js'
import { useComposerUi } from '../chatInput/composerUiState.js'
import { ensureApiKey } from '../settings/settingsDialogState.js'
import { MobileHeader } from './MobileHeader.js'
import styles from './Welcome.module.css'

/** 新对话：参考 chatgpt-ios-ui 的 VoiceOrb 主视觉 + 玻璃 CTA；输入框移动端吸底、桌面居中。 */
export const Welcome = () => {
  const t = useTranslate()
  const isMobile = useIsMobile()
  const setVoiceMode = useComposerUi((state) => state.setVoiceMode)
  return (
    <div className={styles.container}>
      {isMobile ? <MobileHeader empty /> : null}
      <div className={styles.welcome}>
        <div className={styles.intro}>
          <VoiceOrb size={96} />
          <h1 className={styles.greeting}>{t('welcomeMessageChat250808')}</h1>
          <p className={styles.hint}>{t('welcomeHint')}</p>
          {isMobile ? (
            <button
              type="button"
              className={styles.voiceCta}
              aria-label={t('startVoiceConversation')}
              onClick={() => {
                if (ensureApiKey()) {
                  setVoiceMode(true)
                }
              }}
            >
              {t('startVoice')}
            </button>
          ) : null}
        </div>
        <ChatInput sessionId={null} />
      </div>
    </div>
  )
}
