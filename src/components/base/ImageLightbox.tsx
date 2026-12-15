import clsx from 'clsx'
import { useEffect, useState } from 'react'
import { createPortal } from 'react-dom'
import { useTranslate } from '../../i18n/index.js'
import { IconDownload, IconX } from './referenceIcons.js'
import { usePresence } from './usePresence.js'
import styles from './ImageLightbox.module.css'

export const ImageLightbox = ({
  open,
  src,
  alt,
  onClose,
}: {
  open: boolean
  src: string
  alt: string
  onClose: () => void
}) => {
  const t = useTranslate()
  const { mounted, closing } = usePresence(open, 140)
  const [zoomed, setZoomed] = useState(false)

  useEffect(() => {
    if (!open) {
      setZoomed(false)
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

  if (!mounted || !src) {
    return null
  }

  return createPortal(
    <div
      className={styles.overlay}
      data-closing={closing ? 'true' : undefined}
      aria-hidden={closing || undefined}
      role="dialog"
      aria-label={alt}
      onClick={onClose}
    >
      <div className={styles.topbar} onClick={(event) => event.stopPropagation()}>
        <button type="button" className={styles.tool} onClick={() => setZoomed((v) => !v)}>
          {zoomed ? t('imageZoomOut') : t('imageZoomIn')}
        </button>
        <a className={styles.tool} href={src} download={alt}>
          <IconDownload width={16} height={16} />
          <span>{t('download')}</span>
        </a>
        <button type="button" className={styles.tool} aria-label={t('close')} onClick={onClose}>
          <IconX width={16} height={16} />
        </button>
      </div>
      <div className={styles.stage} onClick={(event) => event.stopPropagation()}>
        <img
          src={src}
          alt={alt}
          className={clsx(styles.image, zoomed && styles.imageZoomed)}
          onClick={() => setZoomed((v) => !v)}
        />
      </div>
    </div>,
    document.body
  )
}
