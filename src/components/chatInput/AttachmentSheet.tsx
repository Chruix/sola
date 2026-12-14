import { useEffect } from 'react'
import { useTranslate } from '../../i18n/index.js'
import {
  NativeIconic_camera_outline_20,
  NativeIconic_paperclip_outline_20,
  NativeIconic_photo_outline_20,
} from '../base/officialNativeIcons.js'
import styles from './AttachmentSheet.module.css'

export type AttachmentPick = 'camera' | 'photos' | 'files'

/**
 * 原生 App 同款附件面板：从输入框下方展开，把输入框整体抬高 270pt。
 * 上半部分是相册最近照片（这里保留可预览的示例缩略图），下方是拍照 / 相册 / 文件。
 */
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
      <div className={styles.sheet}>
        <div className={styles.thumbs} aria-hidden="true">
          {[0, 1, 2, 3, 4].map((index) => (
            <div key={index} className={styles.thumb} data-tone={index}>
              <span className={styles.thumbPick} />
            </div>
          ))}
        </div>
        <div className={styles.options}>
          <button type="button" className={styles.option} onClick={() => onPick('camera')}>
            <NativeIconic_camera_outline_20 className={styles.optionIcon} />
            <span>{t('attachmentTakePhoto')}</span>
          </button>
          <button type="button" className={styles.option} onClick={() => onPick('photos')}>
            <NativeIconic_photo_outline_20 className={styles.optionIcon} />
            <span>{t('attachmentChoosePhoto')}</span>
          </button>
          <button type="button" className={styles.option} onClick={() => onPick('files')}>
            <NativeIconic_paperclip_outline_20 className={styles.optionIcon} />
            <span>{t('attachmentChooseFile')}</span>
          </button>
        </div>
      </div>
    </div>
  )
}
