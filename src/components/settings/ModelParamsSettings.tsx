import { useTranslate } from '../../i18n/index.js'
import {
  listConfiguredModelOptions,
  setModelParams,
  setSmartCompaction,
  setUtilityModel,
  useSettings,
} from '../../services/settings.js'
import { Select } from '../base/Select.js'
import styles from './PersonalSettings.module.css'

const parse = (value: string): number | null => {
  if (!value.trim()) {return null}
  const n = Number(value)
  return Number.isFinite(n) ? n : null
}

/** 基础模型参数：temperature / maxTokens / 预算与辅助模型配置。 */
export const ModelParamsSettings = () => {
  const t = useTranslate()
  const p = useSettings((state) => state.modelParams)
  const utilityModel = useSettings((state) => state.utilityModel)
  const smartCompaction = useSettings((state) => state.smartCompaction)
  useSettings((state) => state.apiConfigs)
  const modelOptions = listConfiguredModelOptions()
  const utilityValue = utilityModel ? `${utilityModel.apiId}::${utilityModel.model}` : ''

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
        <div className={styles.serviceRow}>
          <span className={styles.serviceLabel}>{t('settingsUtilityModel')}</span>
          <Select
            ariaLabel={t('settingsUtilityModel')}
            value={utilityValue}
            options={[
              { value: '', label: t('settingsUtilityModelNone') },
              ...modelOptions.map((opt) => ({
                value: `${opt.apiId}::${opt.model}`,
                label: modelOptions.length > 1 ? `${opt.model} (${opt.apiName})` : opt.model,
              })),
            ]}
            onChange={(val) => {
              if (!val) {
                setUtilityModel(null)
                return
              }
              const sep = val.indexOf('::')
              if (sep > 0) {
                setUtilityModel({ apiId: val.slice(0, sep), model: val.slice(sep + 2) })
              }
            }}
          />
        </div>
        <div className={styles.serviceRow}>
          <span className={styles.serviceLabel}>{t('settingsSmartCompaction')}</span>
          <button
            type="button"
            className={styles.chip + (smartCompaction ? ' ' + styles.chipSelected : '')}
            aria-pressed={smartCompaction}
            onClick={() => setSmartCompaction(!smartCompaction)}
          >
            {smartCompaction ? t('settingsBiometricOn') : t('settingsBiometricOff')}
          </button>
        </div>
        <span className={styles.cardHint}>{t('settingsModelParamsHint')}</span>
      </div>
    </div>
  )
}
