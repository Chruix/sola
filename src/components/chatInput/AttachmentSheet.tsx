import { useEffect } from 'react'
import { useTranslate } from '../../i18n/index.js'
import styles from './AttachmentSheet.module.css'

export type AttachmentPick = 'camera' | 'photos' | 'files'

const CameraIcon = () => (
  <svg width="28" height="28" viewBox="0 0 24 24" fill="none" aria-hidden="true">
    <path
      d="M4 8.5A1.5 1.5 0 0 1 5.5 7h2.3l1.1-2h6.2l1.1 2h2.3A1.5 1.5 0 0 1 20 8.5v9A1.5 1.5 0 0 1 18.5 19h-13A1.5 1.5 0 0 1 4 17.5v-9Z"
      stroke="currentColor"
      strokeWidth="1.7"
      strokeLinejoin="round"
    />
    <circle cx="12" cy="13" r="3.2" stroke="currentColor" strokeWidth="1.7" />
  </svg>
)

const PhotoIcon = () => (
  <svg width="28" height="28" viewBox="0 0 24 24" fill="none" aria-hidden="true">
    <rect x="3.5" y="4.5" width="17" height="15" rx="2.5" stroke="currentColor" strokeWidth="1.7" />
    <circle cx="8.5" cy="9.5" r="1.5" fill="currentColor" />
    <path d="m4.5 16 4.7-4.4 3.2 3 2.3-2.2 4.8 4.6" stroke="currentColor" strokeWidth="1.7" strokeLinejoin="round" />
  </svg>
)

const FileIcon = () => (
  <svg width="28" height="28" viewBox="0 0 24 24" fill="none" aria-hidden="true">
    <path
      d="M20.2 11.7 12.4 19.5a5.4 5.4 0 0 1-7.6-7.6l7.8-7.8a3.6 3.6 0 0 1 5.1 5.1l-7.8 7.8a1.8 1.8 0 0 1-2.6-2.6l7.3-7.3"
      stroke="currentColor"
      strokeWidth="1.7"
      strokeLinecap="round"
      strokeLinejoin="round"
    />
  </svg>
)

/** 官方 App 同款附件面板：最近照片缩略图 + 拍照 / 相册 / 文件。 */
export const AttachmentSheet = ({
  open,
  onClose,
  onPick,
}: {
  open: boolean
  onClose: () => void
  onPick: (kind: AttachmentPick) => void
}) => {
  const t = useTranslate()

  useEffect(() => {
    if (!open) {
      return
    }
    const onKeyDown = (event: KeyboardEvent) => {
      if (event.key === 'Escape') {
        onClose()
      }
    }
    window.addEventListener('keydown', onKeyDown)
    return () => window.removeEventListener('keydown', onKeyDown)
  }, [open, onClose])

  if (!open) {
    return null
  }

  return (
    <div className={styles.root} role="dialog" aria-label={t('uploadFile')}>
      <button type="button" className={styles.backdrop} aria-label={t('close')} onClick={onClose} />
      <div className={styles.sheet}>
        <div className={styles.thumbs} aria-hidden="true">
          {[0, 1, 2, 3].map((index) => (
            <div key={index} className={styles.thumb} data-tone={index}>
              <span className={styles.thumbPick} />
            </div>
          ))}
        </div>
        <div className={styles.options}>
          <button type="button" className={styles.option} onClick={() => onPick('camera')}>
            <CameraIcon />
            <span>{t('attachmentTakePhoto')}</span>
          </button>
          <button type="button" className={styles.option} onClick={() => onPick('photos')}>
            <PhotoIcon />
            <span>{t('attachmentChoosePhoto')}</span>
          </button>
          <button type="button" className={styles.option} onClick={() => onPick('files')}>
            <FileIcon />
            <span>{t('attachmentChooseFile')}</span>
          </button>
        </div>
      </div>
    </div>
  )
}
