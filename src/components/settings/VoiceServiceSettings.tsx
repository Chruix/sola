import { useTranslate } from '../../i18n/index.js'
import { setVoiceService, useSettings, type VoiceServiceKind } from '../../services/settings.js'
import styles from './PersonalSettings.module.css'

const choices: { value: VoiceServiceKind; key: 'voiceServiceDeepseek' | 'voiceServiceOpenai' | 'voiceServiceSystem' }[] = [
  { value: 'deepseek', key: 'voiceServiceDeepseek' },
  { value: 'openai-compatible', key: 'voiceServiceOpenai' },
  { value: 'system', key: 'voiceServiceSystem' },
]

/** 语音服务：ASR / TTS 可独立选 deepseek、OpenAI 兼容或系统语音；OpenAI 兼容填写地址、Key 与模型。 */
export const VoiceServiceSettings = () => {
  const t = useTranslate()
  const voice = useSettings((state) => state.voiceService)
  const needsOpenAI = voice.asr === 'openai-compatible' || voice.tts === 'openai-compatible'
  const select = (field: 'asr' | 'tts', value: string) => setVoiceService({ [field]: value } as Partial<typeof voice>)
  return (
    <div className={styles.setting}>
      <span className={styles.label}>{t('settingsVoiceService')}</span>
      <div className={styles.row}>
        <span className={styles.hint}>{t('settingsAsrService')}</span>
        <select className={styles.select} value={voice.asr} onChange={(e) => select('asr', e.target.value)} aria-label={t('settingsAsrService')}>
          {choices.map((c) => <option key={c.value} value={c.value}>{t(c.key)}</option>)}
        </select>
      </div>
      <div className={styles.row}>
        <span className={styles.hint}>{t('settingsTtsService')}</span>
        <select className={styles.select} value={voice.tts} onChange={(e) => select('tts', e.target.value)} aria-label={t('settingsTtsService')}>
          {choices.map((c) => <option key={c.value} value={c.value}>{t(c.key)}</option>)}
        </select>
      </div>
      {needsOpenAI ? (
        <>
          <input className={styles.input} value={voice.origin} placeholder={t('settingsVoiceOrigin')} onChange={(e) => setVoiceService({ origin: e.target.value })} />
          <input className={styles.input} type="password" value={voice.apiKey} placeholder={t('settingsVoiceKey')} onChange={(e) => setVoiceService({ apiKey: e.target.value })} />
          <input className={styles.input} value={voice.asrModel} placeholder={t('settingsVoiceAsrModel')} onChange={(e) => setVoiceService({ asrModel: e.target.value })} />
          <input className={styles.input} value={voice.ttsModel} placeholder={t('settingsVoiceTtsModel')} onChange={(e) => setVoiceService({ ttsModel: e.target.value })} />
          <input className={styles.input} value={voice.ttsVoice} placeholder={t('settingsVoiceTtsVoice')} onChange={(e) => setVoiceService({ ttsVoice: e.target.value })} />
        </>
      ) : null}
      <span className={styles.hint}>{t('settingsVoiceHint')}</span>
    </div>
  )
}