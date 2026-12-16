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
import { closeSearchPanel, useSearchPanel } from '../components/search/searchPanelState.js'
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
import { triggerNativeHaptic, syncNativeDrawerDragging } from '../services/nativeBridge.js'
import { IconMenu } from '../components/base/referenceIcons.js'
import { CollapsedSider } from '../components/sider/CollapsedSider.js'
import {
  closeMobileSider,
  openMobileSider,
  useMobileSider,
} from '../components/sider/mobileSiderState.js'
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
  const modelSheetOpen = useComposerUi((state) => state.modelSheetOpen)
  const attachmentSheetOpen = useComposerUi((state) => state.attachmentSheetOpen)
  const mainRef = useRef<HTMLElement>(null)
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

  // 全屏 1:1 跟手左右滑动打开/收起移动端侧边栏抽屉（排除全屏浮层及横向可滚动区块）
  useEffect(() => {
    const frameEl = frameRef.current
    const mainEl = mainRef.current
    if (!isMobile || !frameEl || !mainEl) {
      return
    }

    const shouldSkipHorizontalSwipe = (target: EventTarget | null, goingRight: boolean): boolean => {
      if (!(target instanceof Element)) {
        return false
      }
      if (target.closest('[data-no-drawer-swipe], [role="slider"], [role="dialog"], [role="menu"], select')) {
        return true
      }
      const focused = document.activeElement
      if (
        focused instanceof HTMLElement &&
        (focused.tagName === 'TEXTAREA' || focused.tagName === 'INPUT') &&
        target.closest('textarea, input') === focused
      ) {
        return true
      }
      let current: Element | null = target
      while (current && current !== mainEl && current !== frameEl) {
        const overflowX = getComputedStyle(current).overflowX
        if (
          (overflowX === 'auto' || overflowX === 'scroll') &&
          current.scrollWidth > current.clientWidth + 2
        ) {
          if (goingRight ? current.scrollLeft > 1 : current.scrollLeft + current.clientWidth < current.scrollWidth - 1) {
            return true
          }
        }
        current = current.parentElement
      }
      return false
    }

    let dragState: {
      startX: number
      startY: number
      lastX: number
      lastTime: number
      velocityX: number
      wasOpen: boolean
      locked: 'pending' | 'horizontal' | 'vertical'
      target: EventTarget | null
      progress: number
    } | null = null

    const getDrawerEl = () => frameEl.querySelector<HTMLElement>('[data-mobile-drawer]')

    const clearDragStyles = (drawerEl: HTMLElement | null) => {
      delete mainEl.dataset.drawerDragging
      mainEl.style.transform = ''
      mainEl.style.borderRadius = ''
      mainEl.style.boxShadow = ''
      mainEl.style.overflow = ''
      if (drawerEl) {
        delete drawerEl.dataset.drawerDragging
        drawerEl.style.visibility = ''
        const inner = drawerEl.firstElementChild as HTMLElement | null
        if (inner) {
          inner.style.transform = ''
          inner.style.opacity = ''
        }
      }
      syncNativeDrawerDragging(false)
    }

    const onTouchStart = (event: TouchEvent) => {
      if (event.touches.length !== 1) {
        dragState = null
        return
      }
      const ui = useComposerUi.getState()
      if (
        useSettingsDialog.getState().open ||
        useConversationSearch.getState().open ||
        useSearchPanel.getState().entry !== null ||
        ui.modelSheetOpen ||
        ui.attachmentSheetOpen ||
        ui.voiceMode
      ) {
        dragState = null
        return
      }
      const wasOpen = useMobileSider.getState().open
      const touch = event.touches[0]
      if (!wasOpen && event.target instanceof Element && event.target.closest('[data-mobile-drawer]')) {
        dragState = null
        return
      }
      dragState = {
        startX: touch.clientX,
        startY: touch.clientY,
        lastX: touch.clientX,
        lastTime: performance.now(),
        velocityX: 0,
        wasOpen,
        locked: 'pending',
        target: event.target,
        progress: wasOpen ? 1 : 0,
      }
    }

    const onTouchMove = (event: TouchEvent) => {
      if (!dragState || event.touches.length !== 1) {
        return
      }
      const touch = event.touches[0]
      const dx = touch.clientX - dragState.startX
      const dy = touch.clientY - dragState.startY

      if (dragState.locked === 'pending') {
        if (Math.hypot(dx, dy) < 8) {
          return
        }
        if (Math.abs(dy) >= Math.abs(dx) * 0.9) {
          dragState.locked = 'vertical'
          return
        }
        if ((!dragState.wasOpen && dx <= 0) || (dragState.wasOpen && dx >= 0)) {
          dragState.locked = 'vertical'
          return
        }
        if (shouldSkipHorizontalSwipe(dragState.target, dx > 0)) {
          dragState.locked = 'vertical'
          return
        }
        dragState.locked = 'horizontal'
        if (document.activeElement instanceof HTMLElement) {
          document.activeElement.blur()
        }
        syncNativeDrawerDragging(true)
        mainEl.dataset.drawerDragging = 'true'
        const drawerEl = getDrawerEl()
        if (drawerEl) {
          drawerEl.dataset.drawerDragging = 'true'
          drawerEl.style.visibility = 'visible'
        }
      }

      if (dragState.locked !== 'horizontal') {
        return
      }

      event.preventDefault()
      const now = performance.now()
      const dt = Math.max(1, now - dragState.lastTime)
      const instV = (touch.clientX - dragState.lastX) / dt
      dragState.velocityX = dragState.velocityX * 0.4 + instV * 0.6
      dragState.lastX = touch.clientX
      dragState.lastTime = now

      const drawerWidth = Math.min(310, Math.max(200, window.innerWidth - 72))
      const offset = Math.max(0, Math.min(drawerWidth, dragState.wasOpen ? drawerWidth + dx : dx))
      const progress = offset / drawerWidth
      dragState.progress = progress

      mainEl.style.transform = `translate3d(${offset.toFixed(1)}px, 0, 0)`
      mainEl.style.borderRadius = `${(progress * 54).toFixed(1)}px 0 0 ${(progress * 54).toFixed(1)}px`
      mainEl.style.boxShadow = `-10px 0 32px rgba(0, 0, 0, ${(progress * 0.08).toFixed(3)})`
      mainEl.style.overflow = progress > 0.01 ? 'hidden' : ''

      const drawerEl = getDrawerEl()
      const inner = drawerEl?.firstElementChild as HTMLElement | null
      if (inner) {
        inner.style.transform = `translate3d(${((progress - 1) * 22).toFixed(1)}px, 0, 0) scale(${(0.97 + progress * 0.03).toFixed(4)})`
        inner.style.opacity = `${(0.68 + progress * 0.32).toFixed(3)}`
      }
    }

    const onTouchEnd = () => {
      if (!dragState) {
        return
      }
      const finished = dragState
      dragState = null
      const drawerEl = getDrawerEl()
      clearDragStyles(drawerEl)

      if (finished.locked !== 'horizontal') {
        return
      }
      if (!finished.wasOpen) {
        if (finished.progress > 0.25 || finished.velocityX > 0.32) {
          triggerNativeHaptic('light')
          openMobileSider()
        }
      } else if (finished.progress < 0.75 || finished.velocityX < -0.32) {
        closeMobileSider()
      }
    }

    frameEl.addEventListener('touchstart', onTouchStart, { passive: true })
    frameEl.addEventListener('touchmove', onTouchMove, { passive: false })
    frameEl.addEventListener('touchend', onTouchEnd, { passive: true })
    frameEl.addEventListener('touchcancel', onTouchEnd, { passive: true })
    return () => {
      clearDragStyles(getDrawerEl())
      frameEl.removeEventListener('touchstart', onTouchStart)
      frameEl.removeEventListener('touchmove', onTouchMove)
      frameEl.removeEventListener('touchend', onTouchEnd)
      frameEl.removeEventListener('touchcancel', onTouchEnd)
    }
  }, [isMobile, frameRef])

  return (
    <>
      <div
        ref={frameRef}
        className={styles.frame}
        style={chatBackgroundStyle(chatBackground, chatBackgroundImage)}
        aria-hidden={
          settingsOpen ||
          conversationSearchOpen ||
          modelSheetOpen ||
          attachmentSheetOpen ||
          undefined
        }
      >
        {isMobile ? <MobileSider /> : <DesktopSider collapsed={siderCollapsed} />}
        <main
          ref={mainRef}
          className={clsx(styles.main, isMobile && mobileSiderOpen && styles.mainPushed)}
        >
          {isMobile && mobileSiderOpen ? (
            <>
              <button
                type="button"
                className={styles.drawerDismiss}
                aria-label={t('close')}
                onClick={closeMobileSider}
              />
              <button
                type="button"
                className={styles.drawerCloseCircle}
                aria-label={t('closeSidebar')}
                onClick={closeMobileSider}
              >
                <IconMenu />
              </button>
            </>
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
