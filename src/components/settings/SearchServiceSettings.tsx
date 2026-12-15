import { useTranslate } from '../../i18n/index.js'
import { setSearchService, useSettings } from '../../services/settings.js'
import styles from './PersonalSettings.module.css'

/** 联网搜索服务：deepseek 用模型原生搜索；custom 用自定义 HTTP 搜索端点。 */
export const SearchServiceSettings = () => {
  const t = useTranslate()
  const search = useSettings((state) => state.searchService)
  return (
    <div className={styles.setting}>
      <span className={styles.label}>{t('settingsSearchService')}</span>
      <div className={styles.row}>
        <span className={styles.hint}>{t('settingsSearchProvider')}</span>
        <select className={styles.select} value={search.provider} onChange={(e) => setSearchService({ provider: e.target.value === 'custom' ? 'custom' : 'deepseek' })} aria-label={t('settingsSearchProvider')}>
          <option value="deepseek">{t('searchProviderDeepseek')}</option>
          <option value="custom">{t('searchProviderCustom')}</option>
        </select>
      </div>
      {search.provider === 'custom' ? (
        <>
          <input className={styles.input} value={search.endpoint} placeholder={t('settingsSearchEndpoint')} onChange={(e) => setSearchService({ endpoint: e.target.value })} />
          <input className={styles.input} type="password" value={search.apiKey} placeholder={t('settingsSearchKey')} onChange={(e) => setSearchService({ apiKey: e.target.value })} />
        </>
      ) : null}
      <span className={styles.hint}>{t('settingsSearchHint')}</span>
    </div>
  )
}
