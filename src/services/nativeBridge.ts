import { useEffect } from 'react'
import { closeMobileSider, openMobileSider, useMobileSider } from '../components/sider/mobileSiderState.js'
import { useConversationSearch } from '../components/sider/conversationSearchState.js'
import { useSettingsDialog } from '../components/settings/settingsDialogState.js'
import { newChat, useChatStore } from './chat/store.js'
import { setAutoRead, useSettings } from './settings.js'

/** iOS 原生壳在 document start 时打的标记；Web/iOS 浏览器/Android 不设置。 */
export const isNativeIOSShell = (): boolean =>
  typeof document !== 'undefined' && document.documentElement.dataset.nativeShell === 'ios'

type WebkitMessageHandler = { postMessage: (value: unknown) => void }
type NativeWindow = Window & {
  webkit?: { messageHandlers?: { appBridge?: WebkitMessageHandler } }
  __chatDemoNativeBridge?: Record<string, (...args: unknown[]) => unknown>
}

/**
 * 原生顶栏与 React 状态的双向桥：
 * - Swift -> JS: window.__chatDemoNativeBridge.toggleSidebar / toggleAutoRead / newChat / getState
 * - JS -> Swift: appBridge.postMessage({type:'nativeState', autoRead, sidebarOpen, title})
 * 只在 iOS 原生壳里启用，浏览器与 Android 保持原 HTML MobileHeader。
 */
export const useNativeBridge = () => {
  const autoRead = useSettings((state) => state.autoRead)
  const sidebarOpen = useMobileSider((state) => state.open)
  const activeId = useChatStore((state) => state.activeId)
  const settingsOpen = useSettingsDialog((state) => state.open)
  const conversationSearchOpen = useConversationSearch((state) => state.open)
  const topBarVisible = !settingsOpen && !conversationSearchOpen
  const title = useChatStore((state) => {
    if (state.activeId === null) {
      return ''
    }
    return state.sessions.find((item) => item.id === state.activeId)?.title ?? ''
  })

  useEffect(() => {
    if (!isNativeIOSShell()) {
      return
    }
    const win = window as NativeWindow
    win.__chatDemoNativeBridge = {
      toggleSidebar: () => {
        if (useMobileSider.getState().open) {
          closeMobileSider()
        } else {
          openMobileSider()
        }
      },
      toggleAutoRead: () => setAutoRead(!useSettings.getState().autoRead),
      newChat: () => {
        newChat()
        closeMobileSider()
      },
      getState: () => ({
        autoRead: useSettings.getState().autoRead,
        sidebarOpen: useMobileSider.getState().open,
        title: useChatStore.getState().sessions.find((item) => item.id === useChatStore.getState().activeId)?.title ?? '',
      }),
    }
    return () => {
      delete win.__chatDemoNativeBridge
    }
  }, [])

  useEffect(() => {
    if (!isNativeIOSShell()) {
      return
    }
    const win = window as NativeWindow
    document.documentElement.dataset.nativeTopVisible = topBarVisible ? 'true' : 'false'
    win.webkit?.messageHandlers?.appBridge?.postMessage({
      type: 'nativeState',
      autoRead,
      sidebarOpen,
      title,
      topBarVisible,
    })
    return () => {
      delete document.documentElement.dataset.nativeTopVisible
    }
  }, [autoRead, sidebarOpen, title, activeId, topBarVisible])
}
