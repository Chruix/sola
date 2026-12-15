import clsx from 'clsx'
import { useTranslate } from '../../i18n/index.js'
import type { SystemPromptPreset } from '../../services/systemPrompt.js'
import { IconColumns, IconGhost, IconSparkles, IconTrash } from '../base/referenceIcons.js'
import styles from './SlashMenu.module.css'

export type SlashActionItem =
  | { id: string; kind: 'preset'; title: string; subtitle: string; preset: SystemPromptPreset }
  | { id: 'clear' | 'ghost' | 'compare' | 'compact'; kind: 'command'; title: string; subtitle: string }

export const buildSlashItems = (
  query: string,
  presets: readonly SystemPromptPreset[],
  t: ReturnType<typeof useTranslate>,
  hasSession: boolean
): SlashActionItem[] => {
  const q = query.trim().toLowerCase()
  const presetItems: SlashActionItem[] = presets
    .filter((p) => !q || p.name.toLowerCase().includes(q) || p.content.toLowerCase().includes(q))
    .map((preset) => ({
      id: `preset:${preset.id}`,
      kind: 'preset',
      title: preset.name,
      subtitle: '/preset',
      preset,
    }))
  const allCommands: SlashActionItem[] = [
    { id: 'ghost', kind: 'command', title: t('slashGhostTitle'), subtitle: '/ghost' },
    { id: 'compare', kind: 'command', title: t('slashCompareTitle'), subtitle: '/compare' },
    ...(hasSession
      ? [{ id: 'compact' as const, kind: 'command' as const, title: t('slashCompactTitle'), subtitle: '/compact' }]
      : []),
    { id: 'clear', kind: 'command', title: t('slashClearTitle'), subtitle: '/clear' },
  ]
  const commands = allCommands.filter(
    (item) =>
      !q || item.id.includes(q) || item.title.toLowerCase().includes(q) || item.subtitle.includes(q)
  )
  return [...presetItems, ...commands]
}

export const SlashMenu = ({
  items,
  activeIndex,
  onSelect,
}: {
  items: readonly SlashActionItem[]
  activeIndex: number
  onSelect: (item: SlashActionItem) => void
}) => {
  const t = useTranslate()
  const presets = items.filter((item) => item.kind === 'preset')
  const commands = items.filter((item) => item.kind === 'command')

  const renderIcon = (item: SlashActionItem) => {
    if (item.kind === 'preset') {
      return <IconSparkles width={16} height={16} />
    }
    if (item.id === 'ghost') {
      return <IconGhost width={16} height={16} />
    }
    if (item.id === 'compare') {
      return <IconColumns width={16} height={16} />
    }
    if (item.id === 'clear') {
      return <IconTrash width={16} height={16} />
    }
    return <IconSparkles width={16} height={16} />
  }

  return (
    <div className={styles.menu} role="listbox" aria-label={t('slashPresetsHeader')}>
      {items.length === 0 ? <div className={styles.empty}>{t('slashNoMatch')}</div> : null}
      {presets.length > 0 ? <div className={styles.section}>{t('slashPresetsHeader')}</div> : null}
      {presets.map((item) => {
        const index = items.indexOf(item)
        return (
          <button
            key={item.id}
            type="button"
            role="option"
            aria-selected={index === activeIndex}
            className={clsx(styles.item, index === activeIndex && styles.itemActive)}
            onMouseDown={(event) => {
              event.preventDefault()
              onSelect(item)
            }}
          >
            <span className={styles.itemMain}>
              {renderIcon(item)}
              <span className={styles.itemTitle}>{item.title}</span>
            </span>
            <span className={styles.itemSub}>{item.subtitle}</span>
          </button>
        )
      })}
      {commands.length > 0 ? <div className={styles.section}>{t('slashCommandsHeader')}</div> : null}
      {commands.map((item) => {
        const index = items.indexOf(item)
        return (
          <button
            key={item.id}
            type="button"
            role="option"
            aria-selected={index === activeIndex}
            className={clsx(styles.item, index === activeIndex && styles.itemActive)}
            onMouseDown={(event) => {
              event.preventDefault()
              onSelect(item)
            }}
          >
            <span className={styles.itemMain}>
              {renderIcon(item)}
              <span className={styles.itemTitle}>{item.title}</span>
            </span>
            <span className={styles.itemSub}>{item.subtitle}</span>
          </button>
        )
      })}
    </div>
  )
}
