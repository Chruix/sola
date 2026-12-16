import clsx from 'clsx'
import { useState, type ReactNode } from 'react'
import { createPortal } from 'react-dom'
import { useAnchoredPosition, useDismiss } from './anchored.js'
import { usePresence } from './usePresence.js'
import styles from './Menu.module.css'

export type MenuOption = {
  key: string
  label: string
  icon: ReactNode
  danger?: boolean
  onSelect: () => void
}

/** 点击触发，向下展开；点外部或 Esc 关闭；maxHeight 会让较长菜单在内部滚动 */
export const Menu = ({
  options,
  children,
  maxHeight,
}: {
  options: MenuOption[]
  children: (props: { open: boolean; toggle: () => void }) => ReactNode
  maxHeight?: number
}) => {
  const [open, setOpen] = useState(false)
  const { mounted, closing } = usePresence(open, 140)
  const close = () => setOpen(false)
  // 左侧对齐并再左移 5px，让菜单文字与触发元素图标对齐；限制高度时按可用空间摆放
  const { anchorRef, floatingRef, position, side: resolvedSide } = useAnchoredPosition<
    HTMLSpanElement,
    HTMLDivElement
  >(mounted, { align: 'start', alignOffset: -5, offset: 4, maxHeight, minSpace: 160 })
  useDismiss(open, [anchorRef, floatingRef], close)

  return (
    <>
      <span ref={anchorRef} className={styles.anchor}>
        {children({ open, toggle: () => setOpen((value) => !value) })}
      </span>
      {mounted
        ? createPortal(
            <div
              ref={floatingRef}
              className={styles.menu}
              data-side={resolvedSide}
              data-closing={closing ? 'true' : undefined}
              aria-hidden={closing || undefined}
              style={position ?? { top: 0, left: 0, visibility: 'hidden' }}
              role="menu"
            >
              {options.map((option) => (
                <div
                  key={option.key}
                  role="menuitem"
                  className={clsx(styles.option, option.danger && styles.danger)}
                  onClick={() => {
                    setOpen(false)
                    option.onSelect()
                  }}
                >
                  <span className={styles.icon}>{option.icon}</span>
                  {option.label}
                </div>
              ))}
            </div>,
            document.body
          )
        : null}
    </>
  )
}
