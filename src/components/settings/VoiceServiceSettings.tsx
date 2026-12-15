import { useTranslate } from '../../i18n/index.js'
import { setVoiceService, useSettings, type VoiceServiceKind } from '../../services/settings.js'
import { nativeSpeechAvailable } from '../../services/voice/nativeSpeech.js'
import { Select } from '../base/Select.js'
import styles from './PersonalSettings.module.css'

const baseAsrChoices: { value: VoiceServiceKind; key: 'voiceServiceDeepseek' | 'voiceServiceOpenai' | 'voiceServiceSystem' }[] = [
  { value: 'deepseek', key: 'voiceServiceDeepseek' },
  { value: 'openai-compatible', key: 'voiceServiceOpenai' },
]

const ttsChoices: { value: VoiceServiceKind; key: 'voiceServiceDeepseek' | 'voiceServiceOpenai' | 'voiceServiceSystem' }[] = [
  ...baseAsrChoices,
  { value: 'system', key: 'voiceServiceSystem' },
]

/** 语音服务：ASR 可选 deepseek 或 OpenAI 兼容（iOS 原生壳另支持系统语音），TTS 额外支持系统语音。 */
export const VoiceServiceSettings = () => {
  const t = useTranslate()
  const voice = useSettings((state) => state.voiceService)
  const needsOpenAI = voice.asr === 'openai-compatible' || voice.tts === 'openai-compatible'
  const asrChoices = nativeSpeechAvailable()
    ? [...baseAsrChoices, { value: 'system' as const, key: 'voiceServiceSystem' as const }]
    : baseAsrChoices
  const asrOptions = asrChoices.map((choice) => ({ value: choice.value, label: t(choice.key) }))
  const ttsOptions = ttsChoices.map((choice) => ({ value: choice.value, label: t(choice.key) }))
  return (
    <div className={styles.serviceSection}>
      <span className={styles.groupLabel}>{t('settingsVoiceService')}</span>
      <div className={styles.serviceCard}>
        <div className={styles.serviceRow}>
          <span className={styles.serviceLabel}>{t('settingsAsrService')}</span>
          <Select
            ariaLabel={t('settingsAsrService')}
            value={voice.asr}
            options={asrOptions}
            onChange={(value) => setVoiceService({ asr: value })}
          />
        </div>
        <div className={styles.serviceRow}>
          <span className={styles.serviceLabel}>{t('settingsTtsService')}</span>
          <Select
            ariaLabel={t('settingsTtsService')}
            value={voice.tts}
            options={ttsOptions}
            onChange={(value) => setVoiceService({ tts: value })}
          />
        </div>
        {needsOpenAI ? (
          <div className={styles.fieldGroup}>
            <label className={styles.field}>
              <span className={styles.fieldLabel}>{t('settingsVoiceOrigin')}</span>
              <input
                className={styles.input}
                value={voice.origin}
                onChange={(event) => setVoiceService({ origin: event.target.value })}
              />
            </label>
            <label className={styles.field}>
              <span className={styles.fieldLabel}>{t('settingsVoiceKey')}</span>
              <input
                className={styles.input}
                type="password"
                value={voice.apiKey}
                onChange={(event) => setVoiceService({ apiKey: event.target.value })}
              />
            </label>
            <label className={styles.field}>
              <span className={styles.fieldLabel}>{t('settingsVoiceAsrModel')}</span>
              <input
                className={styles.input}
                value={voice.asrModel}
                onChange={(event) => setVoiceService({ asrModel: event.target.value })}
              />
            </label>
            <label className={styles.field}>
              <span className={styles.fieldLabel}>{t('settingsVoiceTtsModel')}</span>
              <input
                className={styles.input}
                value={voice.ttsModel}
                onChange={(event) => setVoiceService({ ttsModel: event.target.value })}
              />
            </label>
            <label className={styles.field}>
              <span className={styles.fieldLabel}>{t('settingsVoiceTtsVoice')}</span>
              <input
                className={styles.input}
                value={voice.ttsVoice}
                onChange={(event) => setVoiceService({ ttsVoice: event.target.value })}
              />
            </label>
          </div>
        ) : null}
        <span className={styles.cardHint}>{t('settingsVoiceHint')}</span>
      </div>
    </div>
  )
}
