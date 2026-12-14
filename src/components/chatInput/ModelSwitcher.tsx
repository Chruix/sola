import clsx from 'clsx'
import { useTranslate } from '../../i18n/index.js'
import { selectModel, useSettings } from '../../services/settings.js'
import { IconCheckOutline16, IconChevronDownOutline14 } from '../base/icons.js'
import { Menu } from '../base/Menu.js'
import styles from './ChatInput.module.css'

/** 输入框里的模型按钮：显示当前模型，菜单列出所有 API 的可用模型，选中后同时切换 API */
export const ModelSwitcher = ({ disabled }: { disabled: boolean }) => {
  const t = useTranslate()
  const configs = useSettings((state) => state.apiConfigs)
  const activeApiId = useSettings((state) => state.activeApiId)
  const active = configs.find((config) => config.id === activeApiId) ?? configs[0]
  const options = configs.flatMap((config) =>
    config.models.map((model) => {
      const current = config.id === active.id && config.model === model
      return {
        key: `${config.id}:${model}`,
        // 多套 API 时附带名称，避免同名模型（如都叫 deepseek-flash）无法区分
        label: configs.length > 1 ? `${model} · ${config.name}` : model,
        icon: current ? <IconCheckOutline16 /> : null,
        onSelect: () => selectModel(config.id, model),
      }
    })
  )

  return (
    <Menu options={options} maxHeight={320}>
      {({ open, toggle }) => (
        <button
          type="button"
          className={clsx(styles.toggle, styles.modelButton)}
          aria-label={t('modelSwitch')}
          aria-haspopup="menu"
          aria-expanded={open}
          disabled={disabled}
          onClick={toggle}
        >
          <span className={styles.modelLabel}>{active.model}</span>
          <IconChevronDownOutline14 />
        </button>
      )}
    </Menu>
  )
}
