import { useMemo, useState } from 'react'
import { useTranslate } from '../../i18n/index.js'
import { mergeModelSelection } from '../../services/modelSelection.js'
import { Button } from '../base/Button.js'
import { Modal } from '../base/Modal.js'
import styles from './Settings.module.css'

/**
 * 「获取可用模型」的结果选择器：可搜索、复选，确认后才更新草稿里的模型列表。
 * 只有点击「更新列表」才改 models 输入框，取消/关闭不改。
 */
export const ModelPickerModal = ({
  candidates,
  configured,
  onClose,
  onApply,
}: {
  candidates: string[]
  configured: string[]
  onClose: () => void
  onApply: (next: string[]) => void
}) => {
  const t = useTranslate()
  const all = useMemo(() => [...new Set(candidates.map((m) => m.trim()).filter(Boolean))], [candidates])
  const configuredUnique = useMemo(() => [...new Set(configured)], [configured])
  // 与 DSH 的「获取可用模型」一致：已配置的候选预勾选；原本没有模型时默认全选。
  const [checked, setChecked] = useState<Set<string>>(
    () => new Set(configuredUnique.length === 0 ? all : configuredUnique.filter((m) => all.includes(m)))
  )
  const [query, setQuery] = useState('')
  const needle = query.trim().toLowerCase()
  const filtered = needle ? all.filter((m) => m.toLowerCase().includes(needle)) : all
  const next = mergeModelSelection(configuredUnique, all, [...checked])
  const changed = next.length !== configuredUnique.length || next.some((m, i) => m !== configuredUnique[i])
  const allFilteredChecked = filtered.length > 0 && filtered.every((m) => checked.has(m))

  const toggle = (model: string) => {
    setChecked((prev) => {
      const nextChecked = new Set(prev)
      if (nextChecked.has(model)) {
        nextChecked.delete(model)
      } else {
        nextChecked.add(model)
      }
      return nextChecked
    })
  }

  const toggleFiltered = () => {
    setChecked((prev) => {
      const nextChecked = new Set(prev)
      for (const model of filtered) {
        if (allFilteredChecked) {
          nextChecked.delete(model)
        } else {
          nextChecked.add(model)
        }
      }
      return nextChecked
    })
  }

  return (
    <Modal
      title={t('apiModelPickerTitle')}
      closable
      className={styles.apiModelPicker}
      overlayClassName={styles.nestedOverlay}
      onClose={onClose}
      notice={next.length === 0 ? <span className={styles.error}>{t('apiModelPickerKeepOne')}</span> : null}
      footer={
        <>
          <Button variant="outlined" size="m" onClick={onClose}>
            {t('cancel')}
          </Button>
          <Button size="m" disabled={!changed || next.length === 0} onClick={() => onApply(next)}>
            {t('apiModelPickerUpdate')}
          </Button>
        </>
      }
    >
      <div className={styles.apiModelPickerBody}>
        <div className={styles.apiModelPickerToolbar}>
          <input
            className={styles.apiModelPickerSearch}
            type="search"
            aria-label={t('apiModelPickerSearch')}
            placeholder={t('apiModelPickerSearch')}
            autoFocus
            autoComplete="off"
            spellCheck={false}
            value={query}
            onChange={(event) => setQuery(event.target.value)}
          />
          <span className={styles.apiModelPickerCount}>
            {t('apiModelPickerCount', { selected: checked.size, total: all.length })}
          </span>
        </div>
        <div className={styles.apiModelPickerList} role="group" aria-label={t('apiModelPickerTitle')}>
          {filtered.length === 0 ? (
            <span className={styles.apiModelPickerEmpty}>{t('apiModelPickerNoMatch')}</span>
          ) : (
            filtered.map((model) => (
              <label key={model} className={styles.apiModelPickerOption}>
                <input
                  type="checkbox"
                  checked={checked.has(model)}
                  onChange={() => toggle(model)}
                />
                <code className={styles.apiModelPickerId}>{model}</code>
              </label>
            ))
          )}
        </div>
        <div className={styles.apiModelPickerFooterLine}>
          <button
            type="button"
            className={styles.apiModelPickerToggleAll}
            disabled={filtered.length === 0}
            onClick={toggleFiltered}
          >
            {t(allFilteredChecked ? 'apiModelPickerClearAll' : 'apiModelPickerSelectAll')}
          </button>
          <span className={styles.apiModelPickerHint}>{t('apiModelPickerHint')}</span>
        </div>
      </div>
    </Modal>
  )
}
