import { useTranslate } from '../../i18n/index.js'
import { setSearchService, useSettings } from '../../services/settings.js'
import { Select } from '../base/Select.js'
import styles from './PersonalSettings.module.css'

/** 联网搜索服务：deepseek 用模型原生搜索；custom 用自定义 HTTP 搜索端点。 */
export const SearchServiceSettings = ({ showLabel = true }: { showLabel?: boolean }) => {
  const t = useTranslate()
  const search = useSettings((state) => state.searchService)
  return (
    <div className={showLabel ? styles.serviceSection : undefined}>
      {showLabel ? <span className={styles.groupLabel}>{t('settingsSearchService')}</span> : null}
      <div className={styles.serviceCard}>
        <div className={styles.serviceRow}>
          <span className={styles.serviceLabel}>{t('settingsSearchProvider')}</span>
          <Select
            ariaLabel={t('settingsSearchProvider')}
            value={search.provider}
            options={[
              { value: 'deepseek', label: t('searchProviderDeepseek') },
              { value: 'custom', label: t('searchProviderCustom') },
            ]}
            onChange={(provider) => setSearchService({ provider })}
          />
        </div>
        {search.provider === 'custom' ? (
          <div className={styles.fieldGroup}>
            <label className={styles.field}>
              <span className={styles.fieldLabel}>{t('settingsSearchEndpoint')}</span>
              <input
                className={styles.input}
                inputMode="url"
                value={search.endpoint}
                onChange={(event) => setSearchService({ endpoint: event.target.value })}
              />
            </label>
            <label className={styles.field}>
              <span className={styles.fieldLabel}>{t('settingsSearchKey')}</span>
              <input
                className={styles.input}
                type="password"
                value={search.apiKey}
                onChange={(event) => setSearchService({ apiKey: event.target.value })}
              />
            </label>
          </div>
        ) : null}
        <span className={styles.cardHint}>{t('settingsSearchHint')}</span>
      </div>
    </div>
  )
}
