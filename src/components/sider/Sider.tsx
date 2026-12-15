import clsx from 'clsx'
import { useEffect, useMemo, useState } from 'react'
import { useTranslate } from '../../i18n/index.js'
import {
  IconCompose,
  IconEllipsis,
  IconGear,
  IconPerson,
  IconSearch,
  IconX,
} from '../base/referenceIcons.js'
import { setSiderCollapsed } from '../../services/settings.js'
import { groupSessions } from '../../services/chat/sessionGroups.js'
import { newChat, removeSession, useChatStore } from '../../services/chat/store.js'
import type { SessionSummary } from '../../services/chat/types.js'
import { Button } from '../base/Button.js'
import { IconButton } from '../base/IconButton.js'
import { Modal } from '../base/Modal.js'
import { showToast } from '../base/toastState.js'
import { openSettings } from '../settings/settingsDialogState.js'
import { openConversationSearch } from './conversationSearchState.js'
import { closeMobileSider, useMobileSider } from './mobileSiderState.js'
import { SessionItem } from './SessionItem.js'
import styles from './Sider.module.css'

/** 展开的侧边栏：名称与收起按钮、开启新对话、按时间分组的会话列表、底部设置；移动端放在抽屉里，收起按钮关闭抽屉 */
export const Sider = ({ mobile = false }: { mobile?: boolean }) => {
  const t = useTranslate()
  const sessions = useChatStore((state) => state.sessions)
  const activeId = useChatStore((state) => state.activeId)
  const [now, setNow] = useState(Date.now)
  const groups = useMemo(() => groupSessions(sessions, now, t), [sessions, now, t])
  const [deleting, setDeleting] = useState<SessionSummary | null>(null)
  const [deletePending, setDeletePending] = useState(false)

  useEffect(() => {
    let timer: ReturnType<typeof setTimeout>
    const refresh = () => {
      clearTimeout(timer)
      const time = Date.now()
      setNow(time)
      const midnight = new Date(time).setHours(24, 0, 0, 0)
      timer = setTimeout(refresh, midnight - time)
    }
    const onVisibilityChange = () => {
      if (document.visibilityState === 'visible') {
        refresh()
      }
    }
    refresh()
    document.addEventListener('visibilitychange', onVisibilityChange)
    window.addEventListener('focus', refresh)
    return () => {
      clearTimeout(timer)
      document.removeEventListener('visibilitychange', onVisibilityChange)
      window.removeEventListener('focus', refresh)
    }
  }, [])

  return (
    <div className={clsx(styles.sider, mobile && styles.mobile)}>
      <div className={styles.top}>
        <div className={styles.appName} aria-label={t('appName')}>
          <span className={styles.brandWord}>{t('appName')}</span>
        </div>
        <div className={styles.topActions}>
          <IconButton
            size="m"
            icon={<IconSearch />}
            tooltip={t('searchConversations')}
            tooltipPlacement="bottom"
            onClick={openConversationSearch}
          />
          {mobile ? null : (
            <IconButton
              size="m"
              icon={<IconX />}
              tooltip={t('collapseSiderbarButton')}
              tooltipPlacement="bottom"
              onClick={() => setSiderCollapsed(true)}
            />
          )}
        </div>
      </div>
      <button
        type="button"
        className={styles.newChat}
        onClick={() => {
          newChat()
          closeMobileSider()
        }}
      >
        <span className={styles.newChatIcon}>
          <IconCompose />
        </span>
        {t('newChat')}
      </button>
      <button
        type="button"
        className={styles.searchBar}
        onClick={() => {
          closeMobileSider()
          openConversationSearch()
        }}
      >
        <IconSearch />
        <span>{t('searchConversations')}</span>
      </button>
      <div className={styles.listWrap}>
        <div className={styles.list}>
          {sessions.length === 0 ? (
            <div className={styles.emptyHint}>{t('siderEmptyHint')}</div>
          ) : null}
          {groups.map((group) => (
            <div key={group.key} className={styles.section}>
              <div className={styles.sectionHeader}>
                <span>{group.label}</span>
              </div>
              {group.sessions.map((session) => (
                <SessionItem
                  key={session.id}
                  session={session}
                  active={session.id === activeId}
                  onDelete={() => setDeleting(session)}
                />
              ))}
            </div>
          ))}
        </div>
      </div>
      <div className={styles.bottom}>
        {mobile ? (
          <>
            <button
              type="button"
              className={styles.mobileNewChat}
              onClick={() => {
                newChat()
                closeMobileSider()
              }}
            >
              <IconCompose />
              <span>{t('newChat')}</span>
            </button>
            <button
              type="button"
              className={styles.settingsButton}
              aria-label={t('settings')}
              onClick={() => {
                closeMobileSider()
                openSettings('general')
              }}
            >
              <IconGear />
            </button>
          </>
        ) : (
          <button
            type="button"
            className={styles.account}
            aria-label={t('settings')}
            onClick={() => {
              closeMobileSider()
              openSettings('general')
            }}
          >
            <span className={styles.avatar}>
              <IconPerson />
            </span>
            <span className={styles.accountName}>{t('localUser')}</span>
            <span className={styles.accountMore}>
              <IconEllipsis />
            </span>
          </button>
        )}
      </div>
      {deleting ? (
        <Modal
          title={t('deleteSessionModalContentTitle')}
          onClose={() => {
            if (!deletePending) {
              setDeleting(null)
            }
          }}
          footer={
            <>
              <Button variant="outlined" disabled={deletePending} onClick={() => setDeleting(null)}>
                {t('cancel')}
              </Button>
              <Button
                variant="danger"
                disabled={deletePending}
                onClick={async () => {
                  setDeletePending(true)
                  try {
                    if (await removeSession(deleting.id)) {
                      setDeleting(null)
                    } else {
                      showToast({ key: 'sessionDeleteFailed', type: 'error' })
                    }
                  } finally {
                    setDeletePending(false)
                  }
                }}
              >
                {t('delete')}
              </Button>
            </>
          }
        >
          {t('deleteSessionWithFilesDescription')}
        </Modal>
      ) : null}
    </div>
  )
}

/** 桌面端侧边栏：收起/展开使用平滑宽度与透明度过渡，不直接卸载造成布局闪跳。 */
export const DesktopSider = ({ collapsed }: { collapsed: boolean }) => (
  <div
    className={clsx(styles.desktopWrap, collapsed && styles.desktopWrapCollapsed)}
    aria-hidden={collapsed}
    ref={(node) => {
      node?.toggleAttribute('inert', collapsed)
    }}
  >
    <Sider />
  </div>
)

/** 移动端抽屉：位于主界面下层，打开时主界面右移并裁切 54px 圆角，点击主界面遮罩关闭。 */
export const MobileSider = () => {
  const open = useMobileSider((state) => state.open)
  return (
    <div
      className={clsx(styles.drawer, !open && styles.drawerHidden)}
      data-mobile-drawer
      aria-hidden={!open}
      ref={(node) => {
        node?.toggleAttribute('inert', !open)
      }}
    >
      <Sider mobile />
    </div>
  )
}
