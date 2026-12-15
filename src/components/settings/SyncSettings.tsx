import { useState } from 'react'
import { useTranslate } from '../../i18n/index.js'
import { exportHistory, importHistory } from '../../services/chat/backup.js'
import { setWebDavSync, useSettings } from '../../services/settings.js'
import {
  decryptSnapshot,
  downloadWebDavSnapshot,
  encryptSnapshot,
  testWebDavConnection,
  uploadWebDavSnapshot,
} from '../../services/sync/encryptedSync.js'
import { showToast } from '../base/toastState.js'
import styles from './PersonalSettings.module.css'

/** 可选端到端加密 WebDAV 备份：默认关闭，所有加密均在本地 Web Crypto AES-256-GCM 完成。 */
export const SyncSettings = () => {
  const t = useTranslate()
  const sync = useSettings((state) => state.webdavSync)
  const [passphrase, setPassphrase] = useState('')
  const [busy, setBusy] = useState(false)

  const handleTest = async () => {
    setBusy(true)
    try {
      const ok = await testWebDavConnection(sync.endpoint, sync.username, sync.password)
      showToast({ key: ok ? 'syncTestOk' : 'syncTestFail', type: ok ? undefined : 'error' })
    } catch {
      showToast({ key: 'syncTestFail', type: 'error' })
    } finally {
      setBusy(false)
    }
  }

  const handleUpload = async () => {
    if (!passphrase.trim()) {
      showToast({ key: 'syncNeedPassphrase', type: 'error' })
      return
    }
    setBusy(true)
    try {
      const { blob } = await exportHistory()
      const plain = new Uint8Array(await blob.arrayBuffer())
      const encrypted = await encryptSnapshot(plain, passphrase)
      await uploadWebDavSnapshot(
        sync.endpoint,
        sync.username,
        sync.password,
        sync.filename,
        encrypted
      )
      showToast({ key: 'syncUploadOk' })
    } catch {
      showToast({ key: 'syncFail', type: 'error' })
    } finally {
      setBusy(false)
    }
  }

  const handleDownload = async () => {
    if (!passphrase.trim()) {
      showToast({ key: 'syncNeedPassphrase', type: 'error' })
      return
    }
    setBusy(true)
    try {
      const encrypted = await downloadWebDavSnapshot(
        sync.endpoint,
        sync.username,
        sync.password,
        sync.filename
      )
      const plain = await decryptSnapshot(encrypted, passphrase)
      const zipCopy = new Uint8Array(new ArrayBuffer(plain.byteLength))
      zipCopy.set(plain)
      const file = new File([zipCopy], 'sola-sync.zip', { type: 'application/zip' })
      const count = await importHistory(file)
      showToast({ key: 'syncRestoreOk', params: { count } })
    } catch {
      showToast({ key: 'syncFail', type: 'error' })
    } finally {
      setBusy(false)
    }
  }

  return (
    <div className={styles.serviceSection}>
      <span className={styles.groupLabel}>{t('syncTitle')}</span>
      <div className={styles.serviceCard}>
        <div className={styles.serviceRow}>
          <span className={styles.serviceLabel}>{t('syncEnable')}</span>
          <button
            type="button"
            className={styles.chip + (sync.enabled ? ' ' + styles.chipSelected : '')}
            aria-pressed={sync.enabled}
            onClick={() => setWebDavSync({ enabled: !sync.enabled })}
          >
            {sync.enabled ? t('settingsBiometricOn') : t('settingsBiometricOff')}
          </button>
        </div>
        {sync.enabled ? (
          <>
            <div className={styles.serviceRow}>
              <span className={styles.serviceLabel}>{t('syncEndpoint')}</span>
              <input
                className={styles.compactInput}
                aria-label={t('syncEndpoint')}
                value={sync.endpoint}
                placeholder="https://dav.example.com/sola"
                onChange={(e) => setWebDavSync({ endpoint: e.target.value })}
              />
            </div>
            <div className={styles.serviceRow}>
              <span className={styles.serviceLabel}>{t('syncUsername')}</span>
              <input
                className={styles.compactInput}
                aria-label={t('syncUsername')}
                value={sync.username}
                onChange={(e) => setWebDavSync({ username: e.target.value })}
              />
            </div>
            <div className={styles.serviceRow}>
              <span className={styles.serviceLabel}>{t('syncPassword')}</span>
              <input
                type="password"
                className={styles.compactInput}
                aria-label={t('syncPassword')}
                value={sync.password}
                onChange={(e) => setWebDavSync({ password: e.target.value })}
              />
            </div>
            <div className={styles.serviceRow}>
              <span className={styles.serviceLabel}>{t('syncFilename')}</span>
              <input
                className={styles.compactInput}
                aria-label={t('syncFilename')}
                value={sync.filename}
                placeholder="sola-backup.enc"
                onChange={(e) => setWebDavSync({ filename: e.target.value })}
              />
            </div>
            <div className={styles.serviceRow}>
              <span className={styles.serviceLabel}>{t('syncPassphrase')}</span>
              <input
                type="password"
                className={styles.compactInput}
                aria-label={t('syncPassphrase')}
                value={passphrase}
                onChange={(e) => setPassphrase(e.target.value)}
              />
            </div>
            <div className={styles.actions}>
              <button
                type="button"
                className={styles.chip}
                disabled={busy || !sync.endpoint.trim()}
                onClick={() => void handleTest()}
              >
                {t('syncTest')}
              </button>
              <button
                type="button"
                className={styles.chip}
                disabled={busy || !sync.endpoint.trim()}
                onClick={() => void handleUpload()}
              >
                {t('syncUpload')}
              </button>
              <button
                type="button"
                className={styles.chip}
                disabled={busy || !sync.endpoint.trim()}
                onClick={() => void handleDownload()}
              >
                {t('syncDownload')}
              </button>
            </div>
          </>
        ) : null}
      </div>
    </div>
  )
}
