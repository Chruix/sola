import clsx from 'clsx'
import { useState } from 'react'
import { useTranslate } from '../../i18n/index.js'
import {
  activateSystemPromptPreset,
  createSystemPromptPreset,
  deleteSystemPromptPreset,
  updateSystemPromptPreset,
  useSettings,
} from '../../services/settings.js'
import type { SystemPromptPreset } from '../../services/systemPrompt.js'
import { Button } from '../base/Button.js'
import { IconEditOutline16, IconTrashOutline16 } from '../base/icons.js'
import { IconButton } from '../base/IconButton.js'
import { Modal } from '../base/Modal.js'
import styles from './PersonalSettings.module.css'

/**
 * 系统提示词库：多条具名提示词可切换启用；留空/选择默认时用内置提示词。
 * 参考 DeepSeek Harness 的 persona 变量：内容里可写 {{date}} / {{time}} / {{model}}。
 */
export const SystemPromptSetting = () => {
  const t = useTranslate()
  const presets = useSettings((state) => state.systemPromptPresets)
  const activeId = useSettings((state) => state.activeSystemPromptId)
  const [editing, setEditing] = useState<SystemPromptPreset | 'new' | null>(null)
  const [deleting, setDeleting] = useState<SystemPromptPreset | null>(null)

  return (
    <div className={styles.setting}>
      <div className={styles.promptHeader}>
        <div className={styles.promptHeaderText}>
          <span className={styles.label}>{t('settingsSystemPrompt')}</span>
          <span className={styles.hint}>{t('settingsSystemPromptHint')}</span>
        </div>
        <Button variant="outlined" size="s" onClick={() => setEditing('new')}>
          {t('settingsSystemPromptNew')}
        </Button>
      </div>
      <div className={styles.promptList}>
        <button
          type="button"
          className={clsx(styles.promptSelect, activeId === null && styles.promptSelectActive)}
          aria-pressed={activeId === null}
          onClick={() => activateSystemPromptPreset(null)}
        >
          <span className={styles.promptSelectText}>
            <span className={styles.promptName}>{t('settingsSystemPromptDefault')}</span>
            <span className={styles.promptPreview}>
              {t('settingsSystemPromptDefaultDescription')}
            </span>
          </span>
          {activeId === null ? (
            <span className={styles.promptBadge}>{t('apiConfigActive')}</span>
          ) : null}
        </button>
        {presets.map((preset) => {
          const active = preset.id === activeId
          return (
            <div key={preset.id} className={styles.promptRow}>
              <button
                type="button"
                className={clsx(styles.promptSelect, active && styles.promptSelectActive)}
                aria-pressed={active}
                onClick={() => activateSystemPromptPreset(preset.id)}
              >
                <span className={styles.promptSelectText}>
                  <span className={styles.promptName}>{preset.name}</span>
                  <span className={styles.promptPreview}>{preset.content}</span>
                </span>
                {active ? <span className={styles.promptBadge}>{t('apiConfigActive')}</span> : null}
              </button>
              <span className={styles.promptActions}>
                <IconButton
                  icon={<IconEditOutline16 />}
                  tooltip={t('settingsSystemPromptEdit')}
                  onClick={() => setEditing(preset)}
                />
                <IconButton
                  icon={<IconTrashOutline16 />}
                  tooltip={t('delete')}
                  onClick={() => setDeleting(preset)}
                />
              </span>
            </div>
          )
        })}
      </div>
      <span className={styles.hint}>{t('settingsSystemPromptVariablesHint')}</span>
      {editing ? (
        <SystemPromptEditor
          preset={editing === 'new' ? null : editing}
          onClose={() => setEditing(null)}
        />
      ) : null}
      {deleting ? (
        <SystemPromptDeleteConfirm preset={deleting} onClose={() => setDeleting(null)} />
      ) : null}
    </div>
  )
}

const SystemPromptEditor = ({
  preset,
  onClose,
}: {
  preset: SystemPromptPreset | null
  onClose: () => void
}) => {
  const t = useTranslate()
  const [name, setName] = useState(preset?.name ?? '')
  const [content, setContent] = useState(preset?.content ?? '')
  const [error, setError] = useState('')

  const save = () => {
    if (!name.trim()) {
      setError(t('settingsSystemPromptNameRequired'))
      return
    }
    if (!content.trim()) {
      setError(t('settingsSystemPromptContentRequired'))
      return
    }
    if (preset) {
      updateSystemPromptPreset(preset.id, name, content)
    } else {
      createSystemPromptPreset(name, content)
    }
    onClose()
  }

  return (
    <Modal
      title={t(preset ? 'settingsSystemPromptEditTitle' : 'settingsSystemPromptNewTitle')}
      closable
      className={styles.promptModal}
      overlayClassName={styles.nestedOverlay}
      onClose={onClose}
      notice={error ? <span className={styles.error}>{error}</span> : null}
      footer={
        <>
          <Button variant="outlined" size="m" onClick={onClose}>
            {t('cancel')}
          </Button>
          <Button size="m" onClick={save}>
            {t('confirm')}
          </Button>
        </>
      }
    >
      <div className={styles.promptForm}>
        <label className={styles.promptField}>
          <span className={styles.promptFieldLabel}>{t('settingsSystemPromptName')}</span>
          <input
            className={styles.input}
            aria-label={t('settingsSystemPromptName')}
            placeholder={t('settingsSystemPromptNamePlaceholder')}
            autoComplete="off"
            value={name}
            onChange={(event) => {
              setName(event.target.value)
              setError('')
            }}
          />
        </label>
        <label className={styles.promptField}>
          <span className={styles.promptFieldLabel}>{t('settingsSystemPromptContent')}</span>
          <textarea
            className={styles.textarea}
            aria-label={t('settingsSystemPromptContent')}
            placeholder={t('settingsSystemPromptContentPlaceholder')}
            value={content}
            onChange={(event) => {
              setContent(event.target.value)
              setError('')
            }}
          />
        </label>
        <span className={styles.hint}>{t('settingsSystemPromptVariablesHint')}</span>
      </div>
    </Modal>
  )
}

const SystemPromptDeleteConfirm = ({
  preset,
  onClose,
}: {
  preset: SystemPromptPreset
  onClose: () => void
}) => {
  const t = useTranslate()
  return (
    <Modal
      title={t('settingsSystemPromptDeleteTitle')}
      overlayClassName={styles.nestedOverlay}
      onClose={onClose}
      footer={
        <>
          <Button variant="outlined" size="m" autoFocus onClick={onClose}>
            {t('cancel')}
          </Button>
          <Button
            variant="danger"
            size="m"
            onClick={() => {
              deleteSystemPromptPreset(preset.id)
              onClose()
            }}
          >
            {t('delete')}
          </Button>
        </>
      }
    >
      {t('settingsSystemPromptDeleteDescription', { name: preset.name })}
    </Modal>
  )
}
