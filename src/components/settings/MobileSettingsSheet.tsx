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
import {
  NativeIconic_check_outline_20,
  NativeIconic_chevron_expand_vertical_outline_20,
  NativeIconic_chevron_left_outline_20,
  NativeIconic_chevron_right_outline_20_small,
  NativeIconic_close_outline_24,
  NativeIconic_data_regular,
  NativeIconic_globe_language_regular,
  NativeIconic_help_outline,
  NativeIconic_info_outline,
  NativeIconic_list_pen_regular,
  NativeIconic_play_media_outline_20,
  NativeIconic_size_regular,
  NativeIconic_sun_regular,
  NativeIconic_user_regular,
  NativeIconic_wand,
} from '../base/officialNativeIcons.js'
import { closeSettings, useSettingsDialog } from './settingsDialogState.js'
import { ApiSettings } from './ApiSettings.js'
import { FontSizeSetting, PersonalizationSettings } from './PersonalSettings.js'
import { VoiceServiceSettings } from './VoiceServiceSettings.js'
import { SearchServiceSettings } from './SearchServiceSettings.js'
import { showToast } from '../base/toastState.js'
import styles from './MobileSettingsSheet.module.css'

type Page = 'root' | 'api' | 'data' | 'language' | 'appearance' | 'voice' | 'font' | 'personal' | 'terms' | 'privacy' | 'help' | 'search'

// 所有图标均取自官方 App（DeepSeek 2.10.1）的矢量资源，按原尺寸绘制。
const Chevron = ({ expand = false }: { expand?: boolean }) =>
  expand ? (
    <NativeIconic_chevron_expand_vertical_outline_20 className={styles.chevron} />
  ) : (
    <NativeIconic_chevron_right_outline_20_small className={styles.chevron} />
  )

const Back = () => <NativeIconic_chevron_left_outline_20 />
const PersonIcon = () => <NativeIconic_user_regular />
const GlobeIcon = () => <NativeIconic_globe_language_regular />
const SunIcon = () => <NativeIconic_sun_regular />
const FontIcon = () => <NativeIconic_size_regular />
const SparkleIcon = () => <NativeIconic_wand />
const SpeakerIcon = () => <NativeIconic_play_media_outline_20 />
const InfoIcon = () => <NativeIconic_info_outline />
const TermsIcon = () => <NativeIconic_list_pen_regular />
const HelpIcon = () => <NativeIconic_help_outline />

const Row = ({
  icon,
  label,
  value,
  onClick,
  expand = false,
}: {
  icon: ReactNode
  label: string
  value?: string
  onClick?: () => void
  expand?: boolean
}) => (
  <button type="button" className={styles.row} onClick={onClick}>
    <span className={styles.rowIcon}>{icon}</span>
    <span className={styles.rowLabel}>{label}</span>
    {value ? <span className={styles.rowValue}>{value}</span> : null}
    <Chevron expand={expand} />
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
      case 'search':
        return t('settingsSearchService')
      case 'terms':
        return t('settingsTerms')
      case 'privacy':
        return t('settingsPrivacy')
      case 'help':
        return t('settingsHelpFeedback')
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
            <NativeIconic_close_outline_24 />
          </button>
        </div>

        {page === 'root' ? (
          <div className={styles.content}>
            <div className={styles.groupLabel}>{t('settingsAccountGroup')}</div>
            <div className={styles.group}>
              <Row icon={<PersonIcon />} label={t('settingsAccountManage')} onClick={() => setPage('api')} />
              <Row icon={<NativeIconic_data_regular />} label={t('settingsDataManage')} onClick={() => setPage('data')} />
            </div>
            <div className={styles.groupLabel}>{t('settingsAppGroup')}</div>
            <div className={styles.group}>
              <Row icon={<GlobeIcon />} label={t('settingsLocalePreference')} value={locale === 'zh-CN' ? t('settingsLocaleZhCN') : t('settingsLocaleEnUS')} onClick={() => setPage('language')} />
              <Row icon={<SunIcon />} label={t('settingsAppearance')} value={themeLabel(themePreference, t)} onClick={() => setPage('appearance')} expand />
              <Row icon={<FontIcon />} label={t('settingsFontSize')} onClick={() => setPage('font')} />
              <Row icon={<SparkleIcon />} label={t('settingsPersonalization')} onClick={() => setPage('personal')} />
            </div>
            <div className={styles.groupLabel}>{t('settingsVoiceGroup')}</div>
            <div className={styles.group}>
              <Row icon={<SpeakerIcon />} label={t('settingsTtsVoice')} onClick={() => setPage('voice')} />
            </div>
            <div className={styles.groupLabel}>{t('settingsAboutGroup')}</div>
            <div className={styles.group}>
              <Row icon={<InfoIcon />} label={t('settingsCheckUpdate')} value={document.querySelector('meta[name="application-version"]')?.getAttribute('content') ?? '0.1.4'} onClick={() => window.open('https://github.com/Chruix/chat-demo-ios/releases', '_blank', 'noopener')} />
              <Row icon={<TermsIcon />} label={t('settingsTerms')} onClick={() => setPage('terms')} />
              <Row icon={<TermsIcon />} label={t('settingsPrivacy')} onClick={() => setPage('privacy')} />
              <Row icon={<HelpIcon />} label={t('settingsHelpFeedback')} onClick={() => setPage('help')} />
            </div>
            <div className={styles.footer}>
              <div>{t('settingsFooterTagline')}</div>
              <div>{t('contentCaveat')}</div>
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
            <VoiceServiceSettings />
          </div>
        ) : null}

        {page === 'font' ? <div className={styles.pageContent}><FontSizeSetting /></div> : null}
        {page === 'personal' ? <div className={styles.pageContent}><PersonalizationSettings /></div> : null}
        {page === 'search' ? <div className={styles.pageContent}><SearchServiceSettings /></div> : null}
        {page === 'terms' ? <div className={styles.pageContent}><div className={styles.docText}>{t('settingsTermsContent')}</div></div> : null}
        {page === 'privacy' ? <div className={styles.pageContent}><div className={styles.docText}>{t('settingsPrivacyContent')}</div></div> : null}
        {page === 'help' ? <div className={styles.pageContent}><div className={styles.docText}>{t('settingsHelpContent')}</div></div> : null}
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
      : t('settingsThemeSystemShort')

const ChoiceRow = ({ label, selected, onClick }: { label: string; selected: boolean; onClick: () => void }) => (
  <button type="button" className={styles.choiceRow} onClick={onClick}>
    <span>{label}</span>
    {selected ? (
      <span className={styles.check}>
        <NativeIconic_check_outline_20 />
      </span>
    ) : null}
  </button>
)