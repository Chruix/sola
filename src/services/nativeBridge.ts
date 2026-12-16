import { useEffect } from 'react'
import { useComposerUi } from '../components/chatInput/composerUiState.js'
import { useSearchPanel } from '../components/search/searchPanelState.js'
import { ensureApiKey, openSettings, useSettingsDialog } from '../components/settings/settingsDialogState.js'
import { useConversationSearch } from '../components/sider/conversationSearchState.js'
import { closeMobileSider, openMobileSider, useMobileSider } from '../components/sider/mobileSiderState.js'
import { setDraftText } from './chat/drafts.js'
import { newChat, useChatStore } from './chat/store.js'
import { setAutoRead, useSettings } from './settings.js'

/** iOS 原生壳在 document start 时打的标记；Web/iOS 浏览器/Android 不设置。 */
export const isNativeIOSShell = (): boolean =>
  typeof document !== 'undefined' && document.documentElement.dataset.nativeShell === 'ios'

export type NativeHapticStyle = 'light' | 'medium' | 'selection' | 'success'

type WebkitMessageHandler = { postMessage: (value: unknown) => void }
type NativeWindow = Window & {
  webkit?: { messageHandlers?: { appBridge?: WebkitMessageHandler } }
  __chatDemoNativeBridge?: Record<string, (...args: unknown[]) => unknown>
}

/** 触发 iOS 原生触觉反馈；浏览器与 Android 下为空操作。 */
export const triggerNativeHaptic = (style: NativeHapticStyle = 'light') => {
  if (!isNativeIOSShell()) {
    return
  }
  const win = window as NativeWindow
  win.webkit?.messageHandlers?.appBridge?.postMessage({ type: 'haptic', style })
}

/** 将生物识别锁屏开关同步给 iOS 原生壳。 */
export const syncNativeBiometricLock = (enabled: boolean) => {
  if (!isNativeIOSShell()) {
    return
  }
  const win = window as NativeWindow
  win.webkit?.messageHandlers?.appBridge?.postMessage({ type: 'biometricLock', enabled })
}

/** 抽屉手势拖动期间立即通知原生顶栏让位，松手或状态切换后恢复。 */
export const syncNativeDrawerDragging = (dragging: boolean) => {
  if (!isNativeIOSShell()) {
    return
  }
  const win = window as NativeWindow
  win.webkit?.messageHandlers?.appBridge?.postMessage({ type: 'drawerDrag', dragging })
}

/**
 * 原生顶栏与 React 状态的双向桥：
 * - Swift -> JS: window.__chatDemoNativeBridge.{toggleSidebar, openSidebar, closeSidebar, toggleAutoRead, newChat, setVoiceMode, getState}
 * - JS -> Swift: appBridge.postMessage({type:'nativeState', autoRead, sidebarOpen, title, topBarVisible, isEmpty, voiceMode})
 * 只在 iOS 原生壳里启用，浏览器与 Android 保持原 HTML MobileHeader。
 */
export const useNativeBridge = () => {
  const autoRead = useSettings((state) => state.autoRead)
  const biometricLock = useSettings((state) => state.biometricLock)
  const sidebarOpen = useMobileSider((state) => state.open)
  const activeId = useChatStore((state) => state.activeId)
  const settingsOpen = useSettingsDialog((state) => state.open)
  const conversationSearchOpen = useConversationSearch((state) => state.open)
  const searchPanelOpen = useSearchPanel((state) => state.entry !== null)
  const voiceMode = useComposerUi((state) => state.voiceMode)
  const ephemeralMode = useComposerUi((state) => state.ephemeralMode)
  const modelSheetOpen = useComposerUi((state) => state.modelSheetOpen)
  const attachmentSheetOpen = useComposerUi((state) => state.attachmentSheetOpen)
  const fullScreenOverlayOpen = settingsOpen || conversationSearchOpen || searchPanelOpen
  const topBarVisible =
    !fullScreenOverlayOpen && !modelSheetOpen && !attachmentSheetOpen && !sidebarOpen
  const isEmpty = activeId === null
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
      openSidebar: () => openMobileSider(),
      closeSidebar: () => closeMobileSider(),
      toggleAutoRead: () => setAutoRead(!useSettings.getState().autoRead),
      newChat: () => {
        newChat()
        closeMobileSider()
      },
      setVoiceMode: (enabled: unknown) => {
        const next = Boolean(enabled)
        if (!next || ensureApiKey()) {
          useComposerUi.getState().setVoiceMode(next)
        }
      },
      toggleEphemeral: () => {
        const ui = useComposerUi.getState()
        ui.setEphemeralMode(!ui.ephemeralMode)
      },
      openVoiceSettings: () => openSettings('general', 'voice'),
      openPrompt: (text: unknown) => {
        newChat()
        closeMobileSider()
        useComposerUi.getState().setVoiceMode(false)
        if (typeof text === 'string' && text.trim()) {
          setDraftText(null, text.trim())
        }
      },
      getState: () => ({
        autoRead: useSettings.getState().autoRead,
        sidebarOpen: useMobileSider.getState().open,
        isEmpty: useChatStore.getState().activeId === null,
        voiceMode: useComposerUi.getState().voiceMode,
        ephemeralMode: useComposerUi.getState().ephemeralMode,
        title:
          useChatStore
            .getState()
            .sessions.find((item) => item.id === useChatStore.getState().activeId)?.title ?? '',
      }),
    }
    syncNativeBiometricLock(useSettings.getState().biometricLock)
    return () => {
      delete win.__chatDemoNativeBridge
    }
  }, [])

  useEffect(() => {
    syncNativeBiometricLock(biometricLock)
  }, [biometricLock])

  useEffect(() => {
    if (!isNativeIOSShell()) {
      return
    }
    const win = window as NativeWindow
    document.documentElement.dataset.nativeTopVisible = fullScreenOverlayOpen ? 'false' : 'true'
    win.webkit?.messageHandlers?.appBridge?.postMessage({
      type: 'nativeState',
      autoRead,
      sidebarOpen,
      title,
      topBarVisible,
      isEmpty,
      voiceMode,
      ephemeralMode,
    })
    return () => {
      delete document.documentElement.dataset.nativeTopVisible
    }
  }, [
    autoRead,
    sidebarOpen,
    title,
    activeId,
    topBarVisible,
    fullScreenOverlayOpen,
    isEmpty,
    voiceMode,
    ephemeralMode,
  ])
}
