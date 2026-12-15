import { useTranslate } from '../../i18n/index.js'
import { setModelParams, useSettings } from '../../services/settings.js'
import styles from './PersonalSettings.module.css'

const parse = (value: string): number | null => {
  if (!value.trim()) {return null}
  const n = Number(value)
  return Number.isFinite(n) ? n : null
}

/** 基础模型参数：temperature / maxTokens 留空表示使用服务商默认。 */
export const ModelParamsSettings = () => {
  const t = useTranslate()
  const p = useSettings((state) => state.modelParams)
  return (
    <div className={styles.setting}>
      <span className={styles.label}>{t('settingsModelParams')}</span>
      <div className={styles.row}>
        <span className={styles.hint}>{t('settingsModelTemperature')}</span>
        <input className={styles.select} inputMode="decimal" value={p.temperature === null ? '' : String(p.temperature)} placeholder="0.7" onChange={(e) => setModelParams({ temperature: parse(e.target.value) })} />
      </div>
      <div className={styles.row}>
        <span className={styles.hint}>{t('settingsModelMaxTokens')}</span>
        <input className={styles.select} inputMode="numeric" value={p.maxTokens === null ? '' : String(p.maxTokens)} placeholder="8192" onChange={(e) => setModelParams({ maxTokens: parse(e.target.value) })} />
      </div>
      <div className={styles.row}>
        <span className={styles.hint}>{t('settingsContextBudget')}</span>
        <input className={styles.select} inputMode="numeric" value={p.contextBudgetTokens === null ? '' : String(p.contextBudgetTokens)} placeholder="24000" onChange={(e) => setModelParams({ contextBudgetTokens: parse(e.target.value) })} />
      </div>
      <span className={styles.hint}>{t('settingsModelParamsHint')}</span>
    </div>
  )
}