import { useEffect, useRef, type CSSProperties } from 'react'
import clsx from 'clsx'
import { useTranslate } from '../i18n/index.js'
import { useSettings } from '../services/settings.js'
import { useNativeBridge } from '../services/nativeBridge.js'
import { useIsMobile, useMobileViewport, usePreventPageScroll } from './viewport.js'
import {
  bindChatPersistence,
  initChat,
  newChat,
  retrySaveSessions,
  selectSession,
  stopReply,
  useChatStore,
} from '../services/chat/store.js'
import { SearchPanel } from '../components/search/SearchPanel.js'
import { closeSearchPanel } from '../components/search/searchPanelState.js'
import { SessionView } from '../components/session/SessionView.js'
import { MobileHeader } from '../components/session/MobileHeader.js'
import { Welcome } from '../components/session/Welcome.js'
import { SettingsDialog } from '../components/settings/SettingsDialog.js'
import { useSettingsDialog } from '../components/settings/settingsDialogState.js'
import { Toast } from '../components/base/Toast.js'
import { showToast } from '../components/base/toastState.js'
import { onUploadNotice } from '../services/attachments.js'
import { Button } from '../components/base/Button.js'
import { stopReadAloud } from '../services/speech/readAloud.js'
import { CollapsedSider } from '../components/sider/CollapsedSider.js'
import { closeMobileSider, useMobileSider } from '../components/sider/mobileSiderState.js'
import { DesktopSider, MobileSider } from '../components/sider/Sider.js'
import {
  closeConversationSearch,
  openConversationSearch,
  useConversationSearch,
} from '../components/sider/conversationSearchState.js'
import { ConversationSearch } from '../components/sider/ConversationSearch.js'
import { useComposerUi } from '../components/chatInput/composerUiState.js'
import styles from './App.module.css'

const CHAT_BACKGROUND_GRADIENTS: Record<string, string> = {
  warm: 'radial-gradient(1200px 640px at 50% 0%, rgba(255, 192, 120, 0.24), transparent 72%)',
  mist: 'radial-gradient(1200px 640px at 50% 0%, rgba(101, 157, 255, 0.2), transparent 72%)',
  sage: 'radial-gradient(1200px 640px at 50% 0%, rgba(111, 192, 135, 0.22), transparent 72%)',
}

/** 聊天背景只作用于主内容区的外框；图片用 cover 铺满，纯色预设用低透明度渐变，深浅主题都可用。 */
const chatBackgroundStyle = (
  background: string,
  image: string
): CSSProperties | undefined => {
  const gradient = CHAT_BACKGROUND_GRADIENTS[background]
  if (gradient) {
    return { backgroundImage: gradient }
  }
  if (background === 'image' && image) {
    return { backgroundImage: `url("${image}")`, backgroundSize: 'cover', backgroundPosition: 'center' }
  }
  return undefined
}

export const App = () => {
  useNativeBridge()
  const t = useTranslate()
  const isMobile = useIsMobile()
  const locale = useSettings((state) => state.locale)
  const fontSize = useSettings((state) => state.fontSize)
  const chatBackground = useSettings((state) => state.chatBackground)
  const chatBackgroundImage = useSettings((state) => state.chatBackgroundImage)
  // 移动端侧边栏以独立抽屉管理开合状态
  const siderCollapsed = useSettings((state) => state.siderCollapsed) && !isMobile
  const mobileSiderOpen = useMobileSider((state) => state.open)
  const settingsOpen = useSettingsDialog((state) => state.open)
  const conversationSearchOpen = useConversationSearch((state) => state.open)
  const ready = useChatStore((state) => state.ready)
  const initError = useChatStore((state) => state.initError)
  const saveError = useChatStore((state) => Object.values(state.sessionSaveErrors).some(Boolean))
  const importingHistory = useChatStore((state) => state.importingHistory)
  const session = useChatStore((state) =>
    state.activeId !== null && Object.hasOwn(state.sessionCache, state.activeId)
      ? state.sessionCache[state.activeId]
      : undefined
  )
  const sessionLoadError = useChatStore((state) =>
    state.activeId === null ? false : state.sessionLoadErrors[state.activeId] === true
  )
  const frameRef = useMobileViewport(isMobile)
  const streaming = useChatStore((state) =>
    state.activeId === null ? false : Object.hasOwn(state.streaming, state.activeId)
  )
  const activeId = useChatStore((state) => state.activeId)
  const drawerSwipeRef = useRef<{ x: number; y: number } | null>(null)
  usePreventPageScroll(isMobile)

  useEffect(() => {
    document.documentElement.lang = locale
  }, [locale])

  useEffect(() => {
    document.body.dataset.chatFontSize = fontSize
  }, [fontSize])

  // 文件数、存储空间达到上限时，附件上只显示「上传失败」，原因用 toast 说明
  useEffect(() => onUploadNotice(showToast), [])
  useEffect(bindChatPersistence, [])

  // 搜索结果面板只属于当前会话
  useEffect(closeSearchPanel, [activeId])
  // 切换会话时停止朗读
  useEffect(stopReadAloud, [activeId])
  // 移动端选中会话、切换布局后收起抽屉
  useEffect(closeMobileSider, [activeId, isMobile])

  useEffect(() => {
    void initChat()
  }, [])

  // 桌面快捷键：Cmd/Ctrl+K 搜索与收藏，Cmd/Ctrl+N 新对话，Cmd/Ctrl+Shift+G 无痕，Esc 停止生成
  useEffect(() => {
    const onKeyDown = (event: KeyboardEvent) => {
      const mod = event.metaKey || event.ctrlKey
      const key = event.key.toLowerCase()
      if (mod && key === 'k') {
        event.preventDefault()
        if (useConversationSearch.getState().open) {
          closeConversationSearch()
        } else {
          openConversationSearch()
        }
        return
      }
      if (mod && key === 'n') {
        event.preventDefault()
        newChat()
        requestAnimationFrame(() => document.querySelector<HTMLTextAreaElement>('textarea')?.focus())
        return
      }
      if (mod && event.shiftKey && key === 'g' && useChatStore.getState().activeId === null) {
        event.preventDefault()
        const ui = useComposerUi.getState()
        ui.setEphemeralMode(!ui.ephemeralMode)
        return
      }
      if (
        event.key === 'Escape' &&
        !document.querySelector('[role="dialog"], [role="menu"], [role="listbox"]')
      ) {
        const currentId = useChatStore.getState().activeId
        if (currentId !== null && Object.hasOwn(useChatStore.getState().streaming, currentId)) {
          stopReply(currentId)
          stopReadAloud()
        }
      }
    }
    window.addEventListener('keydown', onKeyDown)
    return () => window.removeEventListener('keydown', onKeyDown)
  }, [])

  return (
    <>
      <div
        ref={frameRef}
        className={styles.frame}
        style={chatBackgroundStyle(chatBackground, chatBackgroundImage)}
        aria-hidden={settingsOpen || conversationSearchOpen || undefined}
      >
        {isMobile ? <MobileSider /> : <DesktopSider collapsed={siderCollapsed} />}
        <main className={clsx(styles.main, isMobile && mobileSiderOpen && styles.mainPushed)}>
          {isMobile && mobileSiderOpen ? (
            <button
              type="button"
              className={styles.drawerDismiss}
              aria-label={t('close')}
              onClick={closeMobileSider}
              onTouchStart={(event) => {
                const touch = event.touches[0]
                if (touch) {
                  drawerSwipeRef.current = { x: touch.clientX, y: touch.clientY }
                }
              }}
              onTouchEnd={(event) => {
                const start = drawerSwipeRef.current
                const touch = event.changedTouches[0]
                drawerSwipeRef.current = null
                if (start && touch) {
                  const dx = touch.clientX - start.x
                  const dy = Math.abs(touch.clientY - start.y)
                  if (dx < -36 && dy < 72) {
                    closeMobileSider()
                  }
                }
              }}
            />
          ) : null}
          {saveError ? (
            <div className={styles.saveError} role="alert">
              <span>{t('sessionSaveFailed')}</span>
              <Button
                variant="outlined"
                size="s"
                disabled={importingHistory}
                onClick={retrySaveSessions}
              >
                {t('retry')}
              </Button>
            </div>
          ) : null}
          <div className={styles.content}>
            {siderCollapsed ? <CollapsedSider /> : null}
            {!ready || (activeId !== null && !session) ? (
              <div className={styles.loadingView}>
                {isMobile ? <MobileHeader /> : null}
                <div className={styles.loadingState} role="status" aria-live="polite">
                  <span>
                    {(!ready ? initError : sessionLoadError)
                      ? t(!ready ? 'sessionListLoadFailed' : 'sessionLoadFailed')
                      : t('sessionLoading')}
                  </span>
                  {(!ready ? initError : sessionLoadError) ? (
                    <Button
                      variant="outlined"
                      size="m"
                      onClick={() => {
                        if (!ready) {
                          void initChat()
                        } else if (activeId !== null) {
                          selectSession(activeId)
                        }
                      }}
                    >
                      {t('retry')}
                    </Button>
                  ) : null}
                </div>
              </div>
            ) : session ? (
              <SessionView
                session={session}
                streaming={streaming}
                siderCollapsed={siderCollapsed}
              />
            ) : (
              <Welcome />
            )}
          </div>
        </main>
        <SearchPanel />
      </div>
      <SettingsDialog />
      <ConversationSearch />
      <Toast />
    </>
  )
}
