import { useTranslate } from '../../i18n/index.js'
import styles from './Settings.module.css'

const RELEASES_URL = 'https://github.com/Chruix/chat-demo-ios/releases'

/** 桌面端「关于」：独立产品说明与在应用内展示的服务条款 / 隐私说明 / 帮助。 */
export const AboutSettings = () => {
  const t = useTranslate()
  const version =
    typeof document === 'undefined'
      ? '0.1.5'
      : (document.querySelector('meta[name="application-version"]')?.getAttribute('content') ?? '0.1.5')
  return (
    <div className={styles.aboutPanel}>
      <div className={styles.aboutBlock}>
        <h3 className={styles.aboutHeading}>{t('settingsAboutGroupTitle')}</h3>
        <p className={styles.aboutText}>{t('settingsAboutIntro')}</p>
        <p className={styles.aboutText}>{t('settingsVersionLabel', { version })}</p>
        <a className={styles.aboutLink} href={RELEASES_URL} target="_blank" rel="noreferrer">
          {t('settingsCheckUpdate')} · {t('settingsCheckUpdateHint')}
        </a>
      </div>
      <div className={styles.aboutBlock}>
        <h4 className={styles.aboutHeading}>{t('settingsTerms')}</h4>
        <p className={styles.aboutText}>{t('settingsTermsContent')}</p>
      </div>
      <div className={styles.aboutBlock}>
        <h4 className={styles.aboutHeading}>{t('settingsPrivacy')}</h4>
        <p className={styles.aboutText}>{t('settingsPrivacyContent')}</p>
      </div>
      <div className={styles.aboutBlock}>
        <h4 className={styles.aboutHeading}>{t('settingsHelpFeedback')}</h4>
        <p className={`${styles.aboutText} ${styles.aboutMultiline}`}>{t('settingsHelpContent')}</p>
      </div>
      <div className={styles.aboutBlock}>
        <h4 className={styles.aboutHeading}>{t('shortcutsTitle')}</h4>
        <p className={`${styles.aboutText} ${styles.aboutMultiline}`}>
          {`⌘ / Ctrl + K · ${t('shortcutSearch')}\n⌘ / Ctrl + N · ${t('shortcutNewChat')}\n⌘ / Ctrl + Shift + G · ${t('shortcutGhost')}\nEsc · ${t('shortcutStop')}`}
        </p>
      </div>
      <div className={styles.aboutBlock}>
        <h4 className={styles.aboutHeading}>{t('settingsLicense')}</h4>
        <p className={styles.aboutText}>{t('settingsLicenseContent')}</p>
      </div>
      <p className={styles.aboutText}>{t('settingsSourceNotice')}</p>
    </div>
  )
}
