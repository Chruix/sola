import { useMemo } from 'react'
import { useTranslate } from '../../i18n/index.js'
import { useTheme } from '../../app/theme.js'
import { renderShareCardDataUrl } from '../../services/chat/exportSingle.js'
import { Button } from '../base/Button.js'
import { Modal } from '../base/Modal.js'
import { IconDownload } from '../base/referenceIcons.js'
import { usePresence } from '../base/usePresence.js'
import styles from './ShareCardModal.module.css'

export const ShareCardModal = ({
  open,
  title,
  question,
  answer,
  model,
  onClose,
}: {
  open: boolean
  title: string
  question: string
  answer: string
  model?: string | null
  onClose: () => void
}) => {
  const t = useTranslate()
  const dark = useTheme() === 'dark'
  const { mounted, closing } = usePresence(open, 160)
  const dataUrl = useMemo(() => {
    if (!mounted) {
      return ''
    }
    return renderShareCardDataUrl({ title, question, answer, model, dark })
  }, [mounted, title, question, answer, model, dark])

  const saveCard = () => {
    if (!dataUrl) {
      return
    }
    const link = document.createElement('a')
    link.href = dataUrl
    link.download = `${(title || 'sola-share').replace(/[\\/:*?"<>|]/g, '-').slice(0, 40)}.png`
    document.body.appendChild(link)
    link.click()
    link.remove()
  }

  if (!mounted) {
    return null
  }

  return (
    <Modal closable closing={closing} title={t('shareCardTitle')} onClose={onClose}>
      <div className={styles.body}>
        {dataUrl ? (
          <div className={styles.preview}>
            <img src={dataUrl} alt={t('shareCardTitle')} className={styles.image} />
          </div>
        ) : null}
        <div className={styles.actions}>
          <Button variant="outlined" size="m" onClick={onClose}>
            {t('close')}
          </Button>
          <Button variant="primary" size="m" onClick={saveCard}>
            <IconDownload width={16} height={16} />
            <span>{t('shareCardSave')}</span>
          </Button>
        </div>
      </div>
    </Modal>
  )
}
