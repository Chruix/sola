import { useRef, useState, type ReactNode } from 'react'
import { useTranslate } from '../../i18n/index.js'
import { clearHistory, exportHistory, importHistory } from '../../services/chat/backup.js'
import {
  setLocale,
  setThemePreference,
  setTtsVoice,
  useSettings,
  type ThemePreference,
} from '../../services/settings.js'
import { IconDataOutline16 } from '../base/icons.js'
import { closeSettings, useSettingsDialog } from './settingsDialogState.js'
import { ApiSettings } from './ApiSettings.js'
import { showToast } from '../base/toastState.js'
import styles from './MobileSettingsSheet.module.css'

type Page = 'root' | 'api' | 'data' | 'language' | 'appearance' | 'voice' | 'font' | 'personal'

const Chevron = () => (
  <svg className={styles.chevron} width="16" height="16" viewBox="0 0 24 24" fill="none" aria-hidden="true">
    <path d="m9 5 7 7-7 7" stroke="currentColor" strokeWidth="1.7" strokeLinecap="round" strokeLinejoin="round" />
  </svg>
)

const Back = () => (
  <svg width="22" height="22" viewBox="0 0 24 24" fill="none" aria-hidden="true">
    <path d="m14.5 5-7 7 7 7" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" strokeLinejoin="round" />
  </svg>
)

const PersonIcon = () => (
  <svg width="20" height="20" viewBox="0 0 24 24" fill="none" aria-hidden="true">
    <circle cx="12" cy="8" r="3.3" stroke="currentColor" strokeWidth="1.6" />
    <path d="M5 20a7 7 0 0 1 14 0" stroke="currentColor" strokeWidth="1.6" strokeLinecap="round" />
  </svg>
)

const GlobeIcon = () => (
  <svg width="20" height="20" viewBox="0 0 24 24" fill="none" aria-hidden="true">
    <circle cx="12" cy="12" r="8.5" stroke="currentColor" strokeWidth="1.6" />
    <path d="M3.8 9.5h16.4M3.8 14.5h16.4M12 3.5c2.1 2.2 3.2 5.1 3.2 8.5S14.1 18.3 12 20.5C9.9 18.3 8.8 15.4 8.8 12S9.9 5.7 12 3.5Z" stroke="currentColor" strokeWidth="1.4" />
  </svg>
)

const SunIcon = () => (
  <svg width="20" height="20" viewBox="0 0 24 24" fill="none" aria-hidden="true">
    <circle cx="12" cy="12" r="4" stroke="currentColor" strokeWidth="1.6" />
    <path d="M12 2.5v2M12 19.5v2M2.5 12h2M19.5 12h2M5.3 5.3l1.4 1.4M17.3 17.3l1.4 1.4M18.7 5.3l-1.4 1.4M6.7 17.3l-1.4 1.4" stroke="currentColor" strokeWidth="1.6" strokeLinecap="round" />
  </svg>
)

const FontIcon = () => <span className={styles.aaIcon}>AA</span>

const SparkleIcon = () => (
  <svg width="20" height="20" viewBox="0 0 24 24" fill="none" aria-hidden="true">
    <path d="M12 3.5c.6 4.6 2.4 6.4 6.9 7-4.5.6-6.3 2.4-6.9 7-.6-4.6-2.4-6.4-6.9-7 4.5-.6 6.3-2.4 6.9-7Z" stroke="currentColor" strokeWidth="1.5" strokeLinejoin="round" />
    <path d="M18.5 16.5c.3 2 1.1 2.8 3.1 3.1-2 .3-2.8 1.1-3.1 3.1-.3-2-1.1-2.8-3.1-3.1 2-.3 2.8-1.1 3.1-3.1Z" fill="currentColor" />
  </svg>
)

const SpeakerIcon = () => (
  <svg width="20" height="20" viewBox="0 0 24 24" fill="none" aria-hidden="true">
    <path d="M11 5 6.5 8.7h-3v6.6h3L11 19V5Z" stroke="currentColor" strokeWidth="1.7" strokeLinejoin="round" />
    <path d="M15 9a4.3 4.3 0 0 1 0 6M17.8 6.4a8 8 0 0 1 0 11.2" stroke="currentColor" strokeWidth="1.7" strokeLinecap="round" />
  </svg>
)

const InfoIcon = () => (
  <svg width="20" height="20" viewBox="0 0 24 24" fill="none" aria-hidden="true">
    <circle cx="12" cy="12" r="8.6" stroke="currentColor" strokeWidth="1.6" />
    <path d="M12 10.5v5M12 7.5h.01" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" />
  </svg>
)

const TermsIcon = () => (
  <svg width="20" height="20" viewBox="0 0 24 24" fill="none" aria-hidden="true">
    <path d="M6 3.5h8l4 4v13H6v-17Z" stroke="currentColor" strokeWidth="1.6" strokeLinejoin="round" />
    <path d="M14 3.5v4h4M9 12h6M9 16h4" stroke="currentColor" strokeWidth="1.6" strokeLinecap="round" />
  </svg>
)

const HelpIcon = () => (
  <svg width="20" height="20" viewBox="0 0 24 24" fill="none" aria-hidden="true">
    <circle cx="12" cy="12" r="8.6" stroke="currentColor" strokeWidth="1.6" />
    <path d="M9.8 9.3a2.4 2.4 0 1 1 3.3 2.2c-.7.3-1.1.9-1.1 1.7v.3M12 17h.01" stroke="currentColor" strokeWidth="1.6" strokeLinecap="round" />
  </svg>
)

const LogoutIcon = () => (
  <svg width="20" height="20" viewBox="0 0 24 24" fill="none" aria-hidden="true">
    <path d="M13 4H5.5A1.5 1.5 0 0 0 4 5.5v13A1.5 1.5 0 0 0 5.5 20H13M10 12h11M17.5 8.5 21 12l-3.5 3.5" stroke="currentColor" strokeWidth="1.6" strokeLinecap="round" strokeLinejoin="round" />
  </svg>
)

const Row = ({
  icon,
  label,
  value,
  onClick,
}: {
  icon: ReactNode
  label: string
  value?: string
  onClick?: () => void
}) => (
  <button type="button" className={styles.row} onClick={onClick}>
    <span className={styles.rowIcon}>{icon}</span>
    <span className={styles.rowLabel}>{label}</span>
    {value ? <span className={styles.rowValue}>{value}</span> : null}
    <Chevron />
  </button>
)

export const MobileSettingsSheet = () => {
  const t = useTranslate()
  const requestedSection = useSettingsDialog((state) => state.section)
  const [page, setPage] = useState<Page>(() =>
    requestedSection === 'api' ? 'api' : requestedSection === 'data' ? 'data' : 'root'
  )
  const themePreference = useSettings((state) => state.themePreference)
  const locale = useSettings((state) => state.locale)
  const ttsVoice = useSettings((state) => state.ttsVoice)
  const [importing, setImporting] = useState(false)
  const [deleteConfirming, setDeleteConfirming] = useState(false)
  const importInput = useRef<HTMLInputElement>(null)

  const back = () => setPage('root')
  const title = (() => {
    switch (page) {
      case 'api':
        return t('settingDialogAsideApiOptionLabel')
      case 'data':
        return t('settingsDataManage')
      case 'language':
        return t('settingsLocalePreference')
      case 'appearance':
        return t('settingsAppearance')
      case 'voice':
        return t('settingsTtsVoice')
      case 'font':
        return t('settingsFontSize')
      case 'personal':
        return t('settingsPersonalization')
      default:
        return t('settings')
    }
  })()

  const onImport = async (file: File | undefined) => {
    if (!file || importing) {
      return
    }
    setImporting(true)
    try {
      const count = await importHistory(file)
      showToast({ key: count === 1 ? 'historyImportedOne' : 'historyImported', params: { count } })
    } catch {
      showToast({ key: 'historyImportFailed', type: 'error' })
    } finally {
      setImporting(false)
    }
  }

  const onExport = async () => {
    try {
      const { name, blob } = await exportHistory()
      const url = URL.createObjectURL(blob)
      const link = document.createElement('a')
      link.href = url
      link.download = name
      link.click()
      setTimeout(() => URL.revokeObjectURL(url), 10_000)
    } catch (error) {
      showToast({ key: 'historyExportFailed', params: { message: error instanceof Error ? error.message : String(error) }, type: 'error' })
    }
  }

  return (
    <div className={styles.overlay} role="dialog" aria-modal="true" aria-label={t('settings')}>
      <div className={styles.sheet}>
        <div className={styles.header}>
          {page === 'root' ? <span className={styles.headerSide} /> : (
            <button type="button" className={styles.back} aria-label={t('back')} onClick={back}>
              <Back />
            </button>
          )}
          <div className={styles.title}>{title}</div>
          <button type="button" className={styles.close} aria-label={t('close')} onClick={closeSettings}>
            <span aria-hidden="true">×</span>
          </button>
        </div>

        {page === 'root' ? (
          <div className={styles.content}>
            <div className={styles.groupLabel}>{t('settingsAccountGroup')}</div>
            <div className={styles.group}>
              <Row icon={<PersonIcon />} label={t('settingsAccountManage')} onClick={() => setPage('api')} />
              <Row icon={<IconDataOutline16 />} label={t('settingsDataManage')} onClick={() => setPage('data')} />
            </div>
            <div className={styles.groupLabel}>{t('settingsAppGroup')}</div>
            <div className={styles.group}>
              <Row icon={<GlobeIcon />} label={t('settingsLocalePreference')} value={locale === 'zh-CN' ? t('settingsLocaleZhCN') : t('settingsLocaleEnUS')} onClick={() => setPage('language')} />
              <Row icon={<SunIcon />} label={t('settingsAppearance')} value={themeLabel(themePreference, t)} onClick={() => setPage('appearance')} />
              <Row icon={<FontIcon />} label={t('settingsFontSize')} value={t('settingsFontStandard')} onClick={() => setPage('font')} />
              <Row icon={<SparkleIcon />} label={t('settingsPersonalization')} value={t('settingsPersonalizationDefault')} onClick={() => setPage('personal')} />
            </div>
            <div className={styles.groupLabel}>{t('settingsVoiceGroup')}</div>
            <div className={styles.group}>
              <Row icon={<SpeakerIcon />} label={t('settingsTtsVoice')} value={ttsVoice === 'stella' ? t('settingsTtsVoiceStella') : t('settingsTtsVoiceTide')} onClick={() => setPage('voice')} />
            </div>
            <div className={styles.groupLabel}>{t('settingsAboutGroup')}</div>
            <div className={styles.group}>
              <Row icon={<InfoIcon />} label={t('settingsCheckUpdate')} value="0.1.4" onClick={() => showToast({ key: 'settingsUpToDate' })} />
              <Row icon={<TermsIcon />} label={t('settingsTerms')} onClick={() => window.open('https://www.deepseek.com', '_blank', 'noopener')} />
              <Row icon={<HelpIcon />} label={t('settingsHelpFeedback')} onClick={() => window.open('https://github.com/deepseek-ai/chat-demo', '_blank', 'noopener')} />
              <Row icon={<LogoutIcon />} label={t('settingsLogout')} onClick={() => showToast({ key: 'settingsLocalOnly' })} />
            </div>
            <div className={styles.footer}>
              <div>浙ICP备 2023025841号-3A</div>
              <div>内容由 AI 生成，请仔细甄别，并合法使用</div>
            </div>
          </div>
        ) : null}

        {page === 'api' ? (
          <div className={styles.pageContent}>
            <ApiSettings />
          </div>
        ) : null}

        {page === 'data' ? (
          <div className={styles.pageContent}>
            <div className={styles.dataActions}>
              <button type="button" className={styles.dataButton} onClick={() => importInput.current?.click()} disabled={importing}>
                {importing ? t('historyImport') : t('historyImport')}
              </button>
              <input
                ref={importInput}
                type="file"
                accept=".zip,application/zip,application/x-zip-compressed"
                hidden
                onChange={(event) => {
                  const file = event.target.files?.[0]
                  event.target.value = ''
                  void onImport(file)
                }}
              />
              <button type="button" className={styles.dataButton} onClick={() => void onExport()}>
                {t('exportAllLabel')}
              </button>
              <button
                type="button"
                className={styles.dangerButton}
                onClick={() => {
                  if (!deleteConfirming) {
                    setDeleteConfirming(true)
                    return
                  }
                  setDeleteConfirming(false)
                  void clearHistory()
                    .then(() => showToast({ key: 'historyDeleted' }))
                    .catch(() => showToast({ key: 'historyDeleteFailed', type: 'error' }))
                }}
              >
                {deleteConfirming ? t('confirm') : t('deleteAllSessions')}
              </button>
            </div>
          </div>
        ) : null}

        {page === 'language' ? (
          <div className={styles.pageContent}>
            <ChoiceRow label={t('settingsLocaleZhCN')} selected={locale === 'zh-CN'} onClick={() => { setLocale('zh-CN'); back() }} />
            <ChoiceRow label={t('settingsLocaleEnUS')} selected={locale === 'en-US'} onClick={() => { setLocale('en-US'); back() }} />
          </div>
        ) : null}

        {page === 'appearance' ? (
          <div className={styles.pageContent}>
            <ChoiceRow label={t('avatarMenuSettingsDialogThemeSelectLightOption')} selected={themePreference === 'light'} onClick={() => { setThemePreference('light'); back() }} />
            <ChoiceRow label={t('avatarMenuSettingsDialogThemeSelectDarkOption')} selected={themePreference === 'dark'} onClick={() => { setThemePreference('dark'); back() }} />
            <ChoiceRow label={t('avatarMenuSettingsDialogThemeSelectSystemOption')} selected={themePreference === 'system'} onClick={() => { setThemePreference('system'); back() }} />
          </div>
        ) : null}

        {page === 'voice' ? (
          <div className={styles.pageContent}>
            <ChoiceRow label={t('settingsTtsVoiceStella')} selected={ttsVoice === 'stella'} onClick={() => { setTtsVoice('stella'); back() }} />
            <ChoiceRow label={t('settingsTtsVoiceTide')} selected={ttsVoice === 'tide'} onClick={() => { setTtsVoice('tide'); back() }} />
          </div>
        ) : null}

        {page === 'font' ? <div className={styles.pageContent}><ChoiceRow label={t('settingsFontStandard')} selected onClick={() => back()} /></div> : null}
        {page === 'personal' ? <div className={styles.pageContent}><ChoiceRow label={t('settingsPersonalizationDefault')} selected onClick={() => back()} /></div> : null}
      </div>
    </div>
  )
}

const themeLabel = (
  preference: ThemePreference,
  t: ReturnType<typeof useTranslate>
): string =>
  preference === 'light'
    ? t('avatarMenuSettingsDialogThemeSelectLightOption')
    : preference === 'dark'
      ? t('avatarMenuSettingsDialogThemeSelectDarkOption')
      : t('avatarMenuSettingsDialogThemeSelectSystemOption')

const ChoiceRow = ({ label, selected, onClick }: { label: string; selected: boolean; onClick: () => void }) => (
  <button type="button" className={styles.choiceRow} onClick={onClick}>
    <span>{label}</span>
    {selected ? <span className={styles.check}>✓</span> : null}
  </button>
)
