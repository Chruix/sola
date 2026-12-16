import clsx from 'clsx'
import { useEffect, useLayoutEffect, useRef, useState, type ReactNode } from 'react'
import { useTranslate } from '../../i18n/index.js'
import { clearHistory, exportHistory, importHistory } from '../../services/chat/backup.js'
import {
  selectModel,
  setBiometricLock,
  setFontSize,
  setLocale,
  setThemePreference,
  setTtsVoice,
  useSettings,
  type FontSizePreference,
  type ThemePreference,
} from '../../services/settings.js'
import {
  isNativeIOSShell,
  syncNativeBiometricLock,
  triggerNativeHaptic,
} from '../../services/nativeBridge.js'
import {
  IconCheck,
  IconChevronLeft,
  IconChevronRight,
  IconChevronUpDown,
  IconDatabase,
  IconDoc,
  IconGlobe,
  IconHelp,
  IconInfo,
  IconKey,
  IconLock,
  IconPerson,
  IconSearch,
  IconSliders,
  IconSparkle,
  IconSpeaker,
  IconSun,
  IconType,
  IconX,
} from '../base/referenceIcons.js'
import { Button } from '../base/Button.js'
import { Modal } from '../base/Modal.js'
import { closeSettings, useSettingsDialog } from './settingsDialogState.js'
import { ApiSettings } from './ApiSettings.js'
import { AccentColorSetting, PersonalizationSettings } from './PersonalSettings.js'
import { ModelParamsSettings } from './ModelParamsSettings.js'
import { VoiceServiceSettings } from './VoiceServiceSettings.js'
import { SearchServiceSettings } from './SearchServiceSettings.js'
import { SyncSettings } from './SyncSettings.js'
import { McpSettings } from './McpSettings.js'
import { showToast } from '../base/toastState.js'
import styles from './MobileSettingsSheet.module.css'

type Page =
  | 'root'
  | 'model'
  | 'api'
  | 'params'
  | 'data'
  | 'language'
  | 'appearance'
  | 'voice'
  | 'font'
  | 'personal'
  | 'terms'
  | 'privacy'
  | 'help'
  | 'search'

const FONT_OPTIONS: {
  value: FontSizePreference
  label: 'settingsFontStandard' | 'settingsFontLarge' | 'settingsFontXLarge'
}[] = [
  { value: 'standard', label: 'settingsFontStandard' },
  { value: 'large', label: 'settingsFontLarge' },
  { value: 'xlarge', label: 'settingsFontXLarge' },
]

// 图标统一使用线性 SVG，保持 20–23px 视觉尺寸与 1.8 线宽。
const Chevron = ({ expand = false }: { expand?: boolean }) =>
  expand ? (
    <IconChevronUpDown className={styles.chevron} />
  ) : (
    <IconChevronRight className={styles.chevron} />
  )

const Back = () => <IconChevronLeft />
const PersonIcon = () => <IconPerson />
const GlobeIcon = () => <IconGlobe />
const SunIcon = () => <IconSun />
const FontIcon = () => <IconType />
const SparkleIcon = () => <IconSparkle />
const SearchIcon = () => <IconSearch />
const SpeakerIcon = () => <IconSpeaker />
const InfoIcon = () => <IconInfo />
const TermsIcon = () => <IconDoc />
const HelpIcon = () => <IconHelp />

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

export const MobileSettingsSheet = ({ closing = false }: { closing?: boolean }) => {
  const t = useTranslate()
  const requestedSection = useSettingsDialog((state) => state.section)
  const requestedMobilePage = useSettingsDialog((state) => state.mobilePage)
  const [page, setPage] = useState<Page>(() =>
    requestedMobilePage === 'voice'
      ? 'voice'
      : requestedSection === 'api'
        ? 'api'
        : requestedSection === 'data'
          ? 'data'
          : 'root'
  )
  const [navDir, setNavDir] = useState<'none' | 'forward' | 'back'>('none')
  const themePreference = useSettings((state) => state.themePreference)
  const locale = useSettings((state) => state.locale)
  const ttsVoice = useSettings((state) => state.ttsVoice)
  const fontSize = useSettings((state) => state.fontSize)
  const biometricLock = useSettings((state) => state.biometricLock)
  const apiConfigs = useSettings((state) => state.apiConfigs)
  const activeApiId = useSettings((state) => state.activeApiId)
  const activeConfig = apiConfigs.find((config) => config.id === activeApiId) ?? apiConfigs[0]
  const [importing, setImporting] = useState(false)
  const [deleteModalOpen, setDeleteModalOpen] = useState(false)
  const [deletingAll, setDeletingAll] = useState(false)
  const [swipeOffset, setSwipeOffset] = useState(0)
  const swipeStart = useRef<{ x: number; y: number } | null>(null)
  const importInput = useRef<HTMLInputElement>(null)
  const rootScrollRef = useRef<HTMLDivElement>(null)
  const rootScrollTop = useRef(0)

  const back = () => {
    setSwipeOffset(0)
    setNavDir('back')
    setPage('root')
  }
  const openPage = (next: Page) => {
    if (page === 'root') {
      rootScrollTop.current = rootScrollRef.current?.scrollTop ?? rootScrollTop.current
    }
    setSwipeOffset(0)
    setNavDir('forward')
    setPage(next)
  }

  useLayoutEffect(() => {
    if (page === 'root' && rootScrollRef.current) {
      rootScrollRef.current.scrollTop = rootScrollTop.current
    }
  }, [page])

  useEffect(() => {
    const onKeyDown = (event: KeyboardEvent) => {
      if (event.key !== 'Escape' || closing) {
        return
      }
      // 有子弹窗（如 API 编辑器、删除确认）叠在上方时交由子弹窗处理 Escape。
      if (document.querySelectorAll('[role="dialog"]').length > 1) {
        return
      }
      if (page !== 'root') {
        back()
      } else {
        closeSettings()
      }
    }
    window.addEventListener('keydown', onKeyDown)
    return () => window.removeEventListener('keydown', onKeyDown)
  }, [page, closing])

  const title = (() => {
    switch (page) {
      case 'model':
        return t('modelSwitch')
      case 'api':
        return t('settingDialogAsideApiOptionLabel')
      case 'params':
        return t('settingsModelParams')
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
      showToast({
        key: 'historyExportFailed',
        params: { message: error instanceof Error ? error.message : String(error) },
        type: 'error',
      })
    }
  }

  return (
    <div
      className={styles.overlay}
      data-closing={closing ? 'true' : undefined}
      aria-hidden={closing || undefined}
      role="dialog"
      aria-modal="true"
      aria-label={t('settings')}
    >
      <div
        className={styles.sheet}
        onTouchStart={(event) => {
          if (page === 'root' || event.touches.length !== 1) {
            return
          }
          const touch = event.touches[0]
          if (touch.clientX <= 28) {
            swipeStart.current = { x: touch.clientX, y: touch.clientY }
          }
        }}
        onTouchMove={(event) => {
          const start = swipeStart.current
          if (!start || event.touches.length !== 1) {
            return
          }
          const touch = event.touches[0]
          const dx = touch.clientX - start.x
          const dy = Math.abs(touch.clientY - start.y)
          if (dy > 40 && dx < 24) {
            swipeStart.current = null
            setSwipeOffset(0)
            return
          }
          if (dx > 0) {
            setSwipeOffset(Math.min(dx, 140))
          }
        }}
        onTouchEnd={() => {
          if (!swipeStart.current) {
            return
          }
          swipeStart.current = null
          if (swipeOffset >= 68) {
            back()
          } else {
            setSwipeOffset(0)
          }
        }}
        onTouchCancel={() => {
          swipeStart.current = null
          setSwipeOffset(0)
        }}
      >
        <div className={styles.header}>
          {page === 'root' ? (
            <span className={styles.headerSide} />
          ) : (
            <button type="button" className={styles.back} aria-label={t('back')} onClick={back}>
              <Back />
            </button>
          )}
          <div className={styles.title}>{page === 'root' ? '' : title}</div>
          {page === 'root' ? (
            <button type="button" className={styles.close} aria-label={t('close')} onClick={closeSettings}>
              <IconX />
            </button>
          ) : (
            <span className={styles.headerSide} />
          )}
        </div>

        {page === 'root' ? (
          <div
            ref={rootScrollRef}
            className={clsx(styles.content, navDir === 'back' && styles.contentPop)}
          >
            <div className={styles.profile}>
              <div className={styles.profileAvatar}>
                <PersonIcon />
              </div>
              <div className={styles.profileName}>{t('localUser')}</div>
              <div className={styles.profileMeta}>{t('settingsLocalOnly')}</div>
            </div>
            <div className={styles.groupLabel}>{t('settingsAccountGroup')}</div>
            <div className={styles.group}>
              <Row
                icon={<IconSliders />}
                label={t('settingsCurrentModel')}
                value={activeConfig.model}
                onClick={() => openPage('model')}
              />
              <Row icon={<IconKey />} label={t('settingsAccountManage')} onClick={() => openPage('api')} />
              <Row
                icon={<IconSliders />}
                label={t('settingsModelParams')}
                onClick={() => openPage('params')}
              />
              <Row
                icon={<SearchIcon />}
                label={t('settingsSearchService')}
                onClick={() => openPage('search')}
              />
              <Row
                icon={<IconDatabase />}
                label={t('settingsDataManage')}
                onClick={() => openPage('data')}
              />
            </div>
            <div className={styles.groupLabel}>{t('settingsAppGroup')}</div>
            <div className={styles.group}>
              <Row
                icon={<GlobeIcon />}
                label={t('settingsLocalePreference')}
                value={locale === 'zh-CN' ? t('settingsLocaleZhCN') : t('settingsLocaleEnUS')}
                onClick={() => openPage('language')}
              />
              <Row
                icon={<SunIcon />}
                label={t('settingsAppearance')}
                value={themeLabel(themePreference, t)}
                onClick={() => openPage('appearance')}
              />
              <Row icon={<FontIcon />} label={t('settingsFontSize')} onClick={() => openPage('font')} />
              <Row
                icon={<SparkleIcon />}
                label={t('settingsPersonalization')}
                onClick={() => openPage('personal')}
              />
              {isNativeIOSShell() ? (
                <Row
                  icon={<IconLock />}
                  label={t('settingsBiometricLock')}
                  value={biometricLock ? t('settingsBiometricOn') : t('settingsBiometricOff')}
                  onClick={() => {
                    const next = !biometricLock
                    setBiometricLock(next)
                    syncNativeBiometricLock(next)
                    triggerNativeHaptic('selection')
                  }}
                />
              ) : null}
            </div>
            <div className={styles.groupLabel}>{t('settingsVoiceGroup')}</div>
            <div className={styles.group}>
              <Row icon={<SpeakerIcon />} label={t('settingsTtsVoice')} onClick={() => openPage('voice')} />
            </div>
            <div className={styles.groupLabel}>{t('settingsAboutGroup')}</div>
            <div className={styles.group}>
              <Row
                icon={<InfoIcon />}
                label={t('settingsCheckUpdate')}
                value={
                  document.querySelector('meta[name="application-version"]')?.getAttribute('content') ??
                  '0.1.5'
                }
                onClick={() =>
                  window.open('https://github.com/Chruix/chat-demo-ios/releases', '_blank', 'noopener')
                }
              />
              <Row icon={<TermsIcon />} label={t('settingsTerms')} onClick={() => openPage('terms')} />
              <Row icon={<IconLock />} label={t('settingsPrivacy')} onClick={() => openPage('privacy')} />
              <Row icon={<HelpIcon />} label={t('settingsHelpFeedback')} onClick={() => openPage('help')} />
            </div>
            <div className={styles.footer}>
              <div>{t('settingsFooterTagline')}</div>
              <div>{t('contentCaveat')}</div>
            </div>
          </div>
        ) : null}

        {page === 'model' ? (
          <div
            className={styles.pageContent}
            style={swipeOffset ? { transform: `translate3d(${swipeOffset}px, 0, 0)` } : undefined}
          >
            <div className={styles.choiceGroup}>
              {apiConfigs.flatMap((config) =>
                config.models.map((model) => (
                  <ChoiceRow
                    key={`${config.id}:${model}`}
                    label={apiConfigs.length > 1 ? `${model} · ${config.name}` : model}
                    selected={config.id === activeConfig.id && model === activeConfig.model}
                    onClick={() => {
                      selectModel(config.id, model)
                      back()
                    }}
                  />
                ))
              )}
            </div>
          </div>
        ) : null}

        {page === 'api' ? (
          <div
            className={styles.pageContent}
            style={swipeOffset ? { transform: `translate3d(${swipeOffset}px, 0, 0)` } : undefined}
          >
            <ApiSettings />
          </div>
        ) : null}

        {page === 'params' ? (
          <div
            className={styles.pageContent}
            style={swipeOffset ? { transform: `translate3d(${swipeOffset}px, 0, 0)` } : undefined}
          >
            <ModelParamsSettings />
            <McpSettings />
          </div>
        ) : null}

        {page === 'data' ? (
          <div
            className={styles.pageContent}
            style={swipeOffset ? { transform: `translate3d(${swipeOffset}px, 0, 0)` } : undefined}
          >
            <div className={styles.dataActions}>
              <button
                type="button"
                className={styles.dataButton}
                onClick={() => importInput.current?.click()}
                disabled={importing}
              >
                {importing ? t('historyImporting') : t('historyImport')}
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
                onClick={() => setDeleteModalOpen(true)}
              >
                {t('deleteAllSessions')}
              </button>
            </div>
            <SyncSettings />
          </div>
        ) : null}

        {page === 'language' ? (
          <div
            className={styles.pageContent}
            style={swipeOffset ? { transform: `translate3d(${swipeOffset}px, 0, 0)` } : undefined}
          >
            <div className={styles.choiceGroup}>
              <ChoiceRow
                label={t('settingsLocaleZhCN')}
                selected={locale === 'zh-CN'}
                onClick={() => {
                  setLocale('zh-CN')
                  back()
                }}
              />
              <ChoiceRow
                label={t('settingsLocaleEnUS')}
                selected={locale === 'en-US'}
                onClick={() => {
                  setLocale('en-US')
                  back()
                }}
              />
            </div>
          </div>
        ) : null}

        {page === 'appearance' ? (
          <div
            className={styles.pageContent}
            style={swipeOffset ? { transform: `translate3d(${swipeOffset}px, 0, 0)` } : undefined}
          >
            <div className={styles.choiceGroup}>
              <ChoiceRow
                label={t('avatarMenuSettingsDialogThemeSelectLightOption')}
                selected={themePreference === 'light'}
                onClick={() => {
                  setThemePreference('light')
                  back()
                }}
              />
              <ChoiceRow
                label={t('avatarMenuSettingsDialogThemeSelectDarkOption')}
                selected={themePreference === 'dark'}
                onClick={() => {
                  setThemePreference('dark')
                  back()
                }}
              />
              <ChoiceRow
                label={t('avatarMenuSettingsDialogThemeSelectSystemOption')}
                selected={themePreference === 'system'}
                onClick={() => {
                  setThemePreference('system')
                  back()
                }}
              />
            </div>
            <div className={styles.accentSection}>
              <AccentColorSetting />
            </div>
          </div>
        ) : null}

        {page === 'voice' ? (
          <div
            className={styles.pageContent}
            style={swipeOffset ? { transform: `translate3d(${swipeOffset}px, 0, 0)` } : undefined}
          >
            <div className={styles.choiceGroup}>
              <ChoiceRow
                label={t('settingsTtsVoiceStella')}
                selected={ttsVoice === 'stella'}
                onClick={() => {
                  setTtsVoice('stella')
                  back()
                }}
              />
              <ChoiceRow
                label={t('settingsTtsVoiceTide')}
                selected={ttsVoice === 'tide'}
                onClick={() => {
                  setTtsVoice('tide')
                  back()
                }}
              />
            </div>
            <VoiceServiceSettings />
          </div>
        ) : null}

        {page === 'font' ? (
          <div
            className={styles.pageContent}
            style={swipeOffset ? { transform: `translate3d(${swipeOffset}px, 0, 0)` } : undefined}
          >
            <div className={styles.choiceGroup}>
              {FONT_OPTIONS.map((option) => (
                <ChoiceRow
                  key={option.value}
                  label={t(option.label)}
                  selected={fontSize === option.value}
                  onClick={() => {
                    setFontSize(option.value)
                    back()
                  }}
                />
              ))}
            </div>
          </div>
        ) : null}
        {page === 'personal' ? (
          <div
            className={styles.pageContent}
            style={swipeOffset ? { transform: `translate3d(${swipeOffset}px, 0, 0)` } : undefined}
          >
            <PersonalizationSettings />
          </div>
        ) : null}
        {page === 'search' ? (
          <div
            className={styles.pageContent}
            style={swipeOffset ? { transform: `translate3d(${swipeOffset}px, 0, 0)` } : undefined}
          >
            <SearchServiceSettings showLabel={false} />
          </div>
        ) : null}
        {page === 'terms' ? (
          <div
            className={styles.pageContent}
            style={swipeOffset ? { transform: `translate3d(${swipeOffset}px, 0, 0)` } : undefined}
          >
            <div className={styles.docText}>{t('settingsTermsContent')}</div>
          </div>
        ) : null}
        {page === 'privacy' ? (
          <div
            className={styles.pageContent}
            style={swipeOffset ? { transform: `translate3d(${swipeOffset}px, 0, 0)` } : undefined}
          >
            <div className={styles.docText}>{t('settingsPrivacyContent')}</div>
          </div>
        ) : null}
        {page === 'help' ? (
          <div
            className={styles.pageContent}
            style={swipeOffset ? { transform: `translate3d(${swipeOffset}px, 0, 0)` } : undefined}
          >
            <div className={styles.docText}>{t('settingsHelpContent')}</div>
          </div>
        ) : null}
      </div>
      {deleteModalOpen ? (
        <Modal
          title={t('deleteAllSessionsModalTitle')}
          overlayClassName={styles.nestedOverlay}
          onClose={() => {
            if (!deletingAll) {
              setDeleteModalOpen(false)
            }
          }}
          footer={
            <>
              <Button variant="outlined" disabled={deletingAll} onClick={() => setDeleteModalOpen(false)}>
                {t('cancel')}
              </Button>
              <Button
                variant="danger"
                disabled={deletingAll}
                onClick={async () => {
                  setDeletingAll(true)
                  try {
                    await clearHistory()
                    setDeleteModalOpen(false)
                    showToast({ key: 'historyDeleted' })
                  } catch {
                    showToast({ key: 'historyDeleteFailed', type: 'error' })
                  } finally {
                    setDeletingAll(false)
                  }
                }}
              >
                {t(deletingAll ? 'historyDeleting' : 'deleteAllSessions')}
              </Button>
            </>
          }
        >
          {t('deleteAllSessionsModalDescription')}
        </Modal>
      ) : null}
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
        <IconCheck />
      </span>
    ) : null}
  </button>
)
