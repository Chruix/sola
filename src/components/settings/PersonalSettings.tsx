import { useRef, useState } from 'react'
import clsx from 'clsx'
import { useTranslate } from '../../i18n/index.js'
import { triggerNativeHaptic } from '../../services/nativeBridge.js'
import {
  setAccentColor,
  setChatBackground,
  setChatBackgroundImage,
  setFontSize,
  useSettings,
  type AccentColorPreference,
  type ChatBackgroundPreference,
  type FontSizePreference,
} from '../../services/settings.js'
import { SystemPromptSetting } from './SystemPromptSettings.js'
import { Select } from '../base/Select.js'
import styles from './PersonalSettings.module.css'

const FONT_SIZES: FontSizePreference[] = ['standard', 'large', 'xlarge']

/** 字号：只放大消息正文与 Markdown，不影响控件布局。 */
export const FontSizeSetting = () => {
  const t = useTranslate()
  const fontSize = useSettings((state) => state.fontSize)
  return (
    <div className={styles.row}>
      <span className={styles.label}>{t('settingsFontSize')}</span>
      <Select
        ariaLabel={t('settingsFontSize')}
        value={fontSize}
        options={FONT_SIZES.map((value) => ({
          value,
          label:
            value === 'standard'
              ? t('settingsFontStandard')
              : value === 'large'
                ? t('settingsFontLarge')
                : t('settingsFontXLarge'),
        }))}
        onChange={setFontSize}
      />
    </div>
  )
}

const BACKGROUNDS: ChatBackgroundPreference[] = ['default', 'warm', 'mist', 'sage']

/** 聊天背景：四个预设（默认/暖白/雾蓝/浅绿）或本机图片。 */
export const ChatBackgroundSetting = () => {
  const t = useTranslate()
  const background = useSettings((state) => state.chatBackground)
  const image = useSettings((state) => state.chatBackgroundImage)
  const inputRef = useRef<HTMLInputElement>(null)
  const [error, setError] = useState('')

  const label = (value: ChatBackgroundPreference): string =>
    value === 'default'
      ? t('settingsChatBackgroundDefault')
      : value === 'warm'
        ? t('settingsChatBackgroundWarm')
        : value === 'mist'
          ? t('settingsChatBackgroundMist')
          : t('settingsChatBackgroundSage')

  const chooseImage = (file: File | undefined) => {
    if (!file) {
      return
    }
    if (file.size > 4 * 1024 * 1024) {
      setError(t('settingsChatBackgroundImageTooLarge'))
      return
    }
    const reader = new FileReader()
    reader.onload = () => {
      if (typeof reader.result === 'string') {
        setChatBackgroundImage(reader.result)
        setChatBackground('image')
        setError('')
      }
    }
    reader.onerror = () => setError(t('settingsChatBackgroundImageFailed'))
    reader.readAsDataURL(file)
  }

  return (
    <div className={styles.setting}>
      <span className={styles.label}>{t('settingsChatBackground')}</span>
      <div className={styles.chips} role="radiogroup" aria-label={t('settingsChatBackground')}>
        {BACKGROUNDS.map((value) => (
          <button
            key={value}
            type="button"
            role="radio"
            aria-checked={background === value}
            className={value === background ? styles.chip + ' ' + styles.chipSelected : styles.chip}
            onClick={() => setChatBackground(value)}
          >
            {label(value)}
          </button>
        ))}
        <button
          type="button"
          role="radio"
          aria-checked={background === 'image'}
          className={background === 'image' ? styles.chip + ' ' + styles.chipSelected : styles.chip}
          onClick={() => (image ? setChatBackground('image') : inputRef.current?.click())}
        >
          {t('settingsChatBackgroundImage')}
        </button>
      </div>
      <div className={styles.actions}>
        {background === 'image' && image ? (
          <span
            className={styles.preview}
            style={{ backgroundImage: `url("${image}")` }}
            aria-hidden
          />
        ) : null}
        <button type="button" className={styles.linkButton} onClick={() => inputRef.current?.click()}>
          {t('settingsChatBackgroundImageChoose')}
        </button>
        {image ? (
          <button
            type="button"
            className={styles.linkButton}
            onClick={() => {
              setChatBackgroundImage('')
              setChatBackground('default')
            }}
          >
            {t('settingsChatBackgroundImageClear')}
          </button>
        ) : null}
      </div>
      <span className={styles.hint}>{t('settingsChatBackgroundImageHint')}</span>
      {error ? <span className={styles.error}>{error}</span> : null}
      <input
        ref={inputRef}
        type="file"
        accept="image/*"
        hidden
        onChange={(event) => {
          chooseImage(event.target.files?.[0])
          event.target.value = ''
        }}
      />
    </div>
  )
}

const ACCENT_OPTIONS: {
  value: AccentColorPreference
  label: 'accentMonochrome' | 'accentAmber' | 'accentTerracotta' | 'accentSage' | 'accentMist'
  swatch: string
}[] = [
  { value: 'monochrome', label: 'accentMonochrome', swatch: '#141416' },
  { value: 'amber', label: 'accentAmber', swatch: '#B86B1B' },
  { value: 'terracotta', label: 'accentTerracotta', swatch: '#D65A2B' },
  { value: 'sage', label: 'accentSage', swatch: '#2E6F5E' },
  { value: 'mist', label: 'accentMist', swatch: '#4A617A' },
]

/** 强调色：提供极简素墨与 4 个克制色系，同时影响首页云球与气泡强调色。 */
export const AccentColorSetting = () => {
  const t = useTranslate()
  const accentColor = useSettings((state) => state.accentColor)
  return (
    <div className={styles.setting}>
      <span className={styles.label}>{t('settingsAccentColor')}</span>
      <div className={styles.chips} role="radiogroup" aria-label={t('settingsAccentColor')}>
        {ACCENT_OPTIONS.map((option) => {
          const selected = accentColor === option.value
          return (
            <button
              key={option.value}
              type="button"
              role="radio"
              aria-checked={selected}
              className={clsx(styles.chip, styles.accentChip, selected && styles.chipSelected)}
              onClick={() => {
                triggerNativeHaptic('selection')
                setAccentColor(option.value)
              }}
            >
              <span
                className={clsx(styles.accentDot, option.value === 'monochrome' && styles.accentDotMono)}
                style={{ backgroundColor: option.swatch }}
                aria-hidden="true"
              />
              <span>{t(option.label)}</span>
            </button>
          )
        })}
      </div>
    </div>
  )
}

/** 桌面端「个性化」设置：系统提示词 + 聊天背景。 */
export const PersonalizationSettings = () => (
  <div className={styles.panel}>
    <SystemPromptSetting />
    <ChatBackgroundSetting />
  </div>
)
