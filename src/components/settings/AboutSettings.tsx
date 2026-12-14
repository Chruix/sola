import { useTranslate } from '../../i18n/index.js'

const RELEASES_URL = 'https://github.com/Chruix/chat-demo-ios/releases'

/** 桌面端「关于」：独立产品说明与在应用内展示的服务条款 / 隐私说明 / 帮助。 */
export const AboutSettings = () => {
  const t = useTranslate()
  const version =
    typeof document === 'undefined'
      ? '0.1.4'
      : (document.querySelector('meta[name="application-version"]')?.getAttribute('content') ?? '0.1.4')
  const block = { display: 'flex', flexDirection: 'column' as const, gap: '6px' }
  const heading = { margin: 0, fontSize: '14px', fontWeight: 600, color: 'var(--dsw-alias-label-primary)' }
  const text = { margin: 0, fontSize: '13px', lineHeight: 1.7, color: 'var(--dsw-alias-label-secondary)' }
  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: '18px' }}>
      <div style={block}>
        <h3 style={heading}>{t('settingsAboutGroupTitle')}</h3>
        <p style={text}>{t('settingsAboutIntro')}</p>
        <p style={text}>{t('settingsVersionLabel', { version })}</p>
        <a href={RELEASES_URL} target="_blank" rel="noreferrer" style={{ fontSize: '13px', color: 'var(--dsw-alias-brand-text)' }}>
          {t('settingsCheckUpdate')} · {t('settingsCheckUpdateHint')}
        </a>
      </div>
      <div style={block}>
        <h4 style={heading}>{t('settingsTerms')}</h4>
        <p style={text}>{t('settingsTermsContent')}</p>
      </div>
      <div style={block}>
        <h4 style={heading}>{t('settingsPrivacy')}</h4>
        <p style={text}>{t('settingsPrivacyContent')}</p>
      </div>
      <div style={block}>
        <h4 style={heading}>{t('settingsHelpFeedback')}</h4>
        <p style={{ ...text, whiteSpace: 'pre-line' }}>{t('settingsHelpContent')}</p>
      </div>
      <div style={block}>
        <h4 style={heading}>{t('settingsLicense')}</h4>
        <p style={text}>{t('settingsLicenseContent')}</p>
      </div>
      <p style={text}>{t('settingsSourceNotice')}</p>
    </div>
  )
}
