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
    <div className={styles.serviceSection}>
      <span className={styles.groupLabel}>{t('settingsModelParams')}</span>
      <div className={styles.serviceCard}>
        <div className={styles.serviceRow}>
          <span className={styles.serviceLabel}>{t('settingsModelTemperature')}</span>
          <input
            className={styles.compactInput}
            inputMode="decimal"
            aria-label={t('settingsModelTemperature')}
            value={p.temperature === null ? '' : String(p.temperature)}
            placeholder="0.7"
            onChange={(event) => setModelParams({ temperature: parse(event.target.value) })}
          />
        </div>
        <div className={styles.serviceRow}>
          <span className={styles.serviceLabel}>{t('settingsModelMaxTokens')}</span>
          <input
            className={styles.compactInput}
            inputMode="numeric"
            aria-label={t('settingsModelMaxTokens')}
            value={p.maxTokens === null ? '' : String(p.maxTokens)}
            placeholder="8192"
            onChange={(event) => setModelParams({ maxTokens: parse(event.target.value) })}
          />
        </div>
        <div className={styles.serviceRow}>
          <span className={styles.serviceLabel}>{t('settingsContextBudget')}</span>
          <input
            className={styles.compactInput}
            inputMode="numeric"
            aria-label={t('settingsContextBudget')}
            value={p.contextBudgetTokens === null ? '' : String(p.contextBudgetTokens)}
            placeholder="24000"
            onChange={(event) => setModelParams({ contextBudgetTokens: parse(event.target.value) })}
          />
        </div>
        <span className={styles.cardHint}>{t('settingsModelParamsHint')}</span>
      </div>
    </div>
  )
}
