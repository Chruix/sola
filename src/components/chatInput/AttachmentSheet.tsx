import clsx from 'clsx'
import { useEffect, type ReactNode } from 'react'
import { createPortal } from 'react-dom'
import { useTranslate } from '../../i18n/index.js'
import { usePresence } from '../base/usePresence.js'
import { ThinkingGauge } from '../base/ThinkingGauge.js'
import {
  IconCamera,
  IconCheck,
  IconColumns,
  IconGlobe,
  IconPaperclip,
  IconPhoto,
} from '../base/referenceIcons.js'
import styles from './AttachmentSheet.module.css'

export type AttachmentPick = 'camera' | 'photos' | 'files'

type OptionProps = {
  icon: ReactNode
  label: string
  selected?: boolean
  check?: boolean
  onClick: () => void
}

const Option = ({ icon, label, selected = false, check = false, onClick }: OptionProps) => (
  <button
    type="button"
    className={styles.option}
    data-selected={selected ? 'true' : undefined}
    aria-pressed={check ? selected : undefined}
    onClick={onClick}
  >
    <span className={styles.optionIcon}>{icon}</span>
    <span className={styles.optionLabel}>{label}</span>
    {check && selected ? (
      <span className={styles.optionCheck} aria-hidden="true">
        <IconCheck />
      </span>
    ) : null}
  </button>
)

/** 参考 ChatGPTView.attachmentPopover：280px/48px 圆角底部气泡，68px 行高、44px 圆形图标；只呈现当前真实可执行动作。 */
export const AttachmentSheet = ({
  open,
  onClose,
  onPick,
  showThinking = false,
  thinking = false,
  onToggleThinking,
  showSearch = false,
  search = false,
  onToggleSearch,
  showCompare = false,
  comparing = false,
  onToggleCompare,
}: {
  open: boolean
  onClose: () => void
  onPick: (kind: AttachmentPick) => void
  showThinking?: boolean
  thinking?: boolean
  onToggleThinking?: () => void
  showSearch?: boolean
  search?: boolean
  onToggleSearch?: () => void
  showCompare?: boolean
  comparing?: boolean
  onToggleCompare?: () => void
}) => {
  const t = useTranslate()
  const { mounted, closing } = usePresence(open, 160)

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

  if (!mounted) {
    return null
  }

  return createPortal(
    <div
      className={styles.root}
      data-closing={closing ? 'true' : undefined}
      aria-hidden={closing || undefined}
      role="dialog"
      aria-label={t('uploadFile')}
    >
      <button type="button" className={styles.backdrop} aria-label={t('close')} onClick={onClose} />
      <div className={styles.sheet}>
        <div
          className={clsx(
            styles.options,
            Number(showThinking) + Number(showSearch) + Number(showCompare) > 2 &&
              styles.optionsCompact
          )}
        >
          <Option icon={<IconCamera />} label={t('attachmentTakePhoto')} onClick={() => onPick('camera')} />
          <Option icon={<IconPhoto />} label={t('attachmentChoosePhoto')} onClick={() => onPick('photos')} />
          <Option icon={<IconPaperclip />} label={t('attachmentChooseFile')} onClick={() => onPick('files')} />
          {showThinking && onToggleThinking ? (
            <Option
              icon={<ThinkingGauge />}
              label={t('thinkingSwitch')}
              selected={thinking}
              check
              onClick={onToggleThinking}
            />
          ) : null}
          {showSearch && onToggleSearch ? (
            <Option
              icon={<IconGlobe />}
              label={t('search')}
              selected={search}
              check
              onClick={onToggleSearch}
            />
          ) : null}
          {showCompare && onToggleCompare ? (
            <Option
              icon={<IconColumns />}
              label={t('compareModels')}
              selected={comparing}
              check
              onClick={onToggleCompare}
            />
          ) : null}
        </div>
      </div>
    </div>,
    document.body
  )
}
