import clsx from 'clsx'
import { memo, useCallback, useEffect, useLayoutEffect, useMemo, useRef, useState } from 'react'
import {
  IconArrowUp,
  IconColumns,
  IconGlobe,
  IconLink,
  IconMic,
  IconMicOff,
  IconPaperclip,
  IconPlus,
  IconSparkles,
  IconStop,
  IconVoiceBars,
  IconX,
} from '../base/referenceIcons.js'
import { ModelEffortSheet } from './ModelEffortSheet.js'
import { ThinkingGauge } from '../base/ThinkingGauge.js'
import {
  getActiveApiKey,
  listConfiguredModelOptions,
  setSearch,
  setThinking,
  useSettings,
} from '../../services/settings.js'
import { useIsMobile } from '../../app/viewport.js'
import {
  compactSessionHistory,
  newChat,
  sendMessage,
  setSessionPreset,
  stopReply,
  useChatStore,
} from '../../services/chat/store.js'
import { readWebPage } from '../../services/search/service.js'
import { Modal } from '../base/Modal.js'
import { buildSlashItems, SlashMenu, type SlashActionItem } from './SlashMenu.js'
import {
  addDraftFiles,
  EMPTY_DRAFT,
  getDraft,
  prepareDraftMessage,
  removeDraftAttachment,
  retryDraftAttachment,
  setDraftText,
  useDrafts,
} from '../../services/chat/drafts.js'
import { stopReadAloud, useReadAloud } from '../../services/speech/readAloud.js'
import { computeRmsEnergy, VadTracker } from '../../services/voice/vadVoice.js'
import { triggerNativeHaptic } from '../../services/nativeBridge.js'
import { IconButton } from '../base/IconButton.js'
import { Tooltip } from '../base/Tooltip.js'
import { ensureApiKey } from '../settings/settingsDialogState.js'
import { DragMask, useFileDrop } from './DragMask.js'
import { showToast } from '../base/toastState.js'
import { ACCEPT, useUploads } from '../../services/attachments.js'
import { DraftAttachments } from './DraftAttachments.js'
import { ModelSwitcher } from './ModelSwitcher.js'
import { useVoiceInput } from './useVoiceInput.js'
import { VoiceButton } from './VoiceButton.js'
import { Spectrum } from './Spectrum.js'
import { useTranslate } from '../../i18n/index.js'
import { AttachmentSheet, type AttachmentPick } from './AttachmentSheet.js'
import { useComposerUi } from './composerUiState.js'
import { getModelCapabilities } from '../../services/api/modelCapabilities.js'
import { isLocallyParseableFile } from '../../services/files/localDocumentText.js'
import styles from './ChatInput.module.css'

/** 输入框：自适应高度的文本框 + 文件 + 深度思考与智能搜索开关 + 语音输入 + 发送 / 停止 */
export const ChatInput = memo(function ChatInput({ sessionId }: { sessionId: string | null }) {
  // 切换目标时释放录音、转写和 DOM 状态；文字与附件由草稿服务保留。
  return <Input key={sessionId === null ? 'new' : `session:${sessionId}`} sessionId={sessionId} />
})

const extractFirstUrl = (text: string): { url: string; host: string } | null => {
  const match = /https?:\/\/[^\s<>"')\]}]+/i.exec(text)
  if (!match) {
    return null
  }
  try {
    const parsed = new URL(match[0])
    return { url: parsed.toString(), host: parsed.hostname }
  } catch {
    return null
  }
}

const Input = ({ sessionId }: { sessionId: string | null }) => {
  const t = useTranslate()
  const draft = useDrafts((state) => state.drafts.get(sessionId) ?? EMPTY_DRAFT)
  const { text, attachments } = draft
  const setText = (value: string) => setDraftText(sessionId, value)
  const draftReady = useUploads((state) => prepareDraftMessage(draft, state.tasks) !== null)
  const streaming = useChatStore(
    (state) => sessionId !== null && Object.hasOwn(state.streaming, sessionId)
  )
  const thinking = useSettings((state) => state.thinking)
  const reasoningEffort = useSettings((state) => state.reasoningEffort)
  const apiConfigs = useSettings((state) => state.apiConfigs)
  const activeApiId = useSettings((state) => state.activeApiId)
  const activeConfig = apiConfigs.find((config) => config.id === activeApiId) ?? apiConfigs[0]
  const capabilities = getModelCapabilities(activeConfig.protocol, activeConfig.model)
  const importingHistory = useChatStore((state) => state.importingHistory)
  const isMobile = useIsMobile()
  const search = useSettings((state) => state.search)
  const searchProvider = useSettings((state) => state.searchService.provider)
  const showThinking = capabilities.thinking
  const showSearch = capabilities.search || searchProvider === 'custom'
  const hasToggles = showThinking || showSearch
  const hasAttachmentAction = capabilities.files || capabilities.vision
  const fileInputRef = useRef<HTMLInputElement>(null)
  const textareaRef = useRef<HTMLTextAreaElement>(null)
  const mirrorRef = useRef<HTMLDivElement>(null)
  const wrapperRef = useRef<HTMLDivElement>(null)
  const togglesRef = useRef<HTMLDivElement>(null)
  const [comparePickerOpen, setComparePickerOpen] = useState(false)
  const [slashIndex, setSlashIndex] = useState(0)
  const [dismissedUrls, setDismissedUrls] = useState<string[]>([])
  const [readingUrl, setReadingUrl] = useState(false)
  const [mobileMultiline, setMobileMultiline] = useState(false)
  const voiceMode = useComposerUi((state) => state.voiceMode)
  const setVoiceMode = useComposerUi((state) => state.setVoiceMode)
  const attachmentSheetOpen = useComposerUi((state) => state.attachmentSheetOpen)
  const setAttachmentSheetOpen = useComposerUi((state) => state.setAttachmentSheetOpen)
  const modelSheetOpen = useComposerUi((state) => state.modelSheetOpen)
  const setModelSheetOpen = useComposerUi((state) => state.setModelSheetOpen)
  const handsFreeVoice = useComposerUi((state) => state.handsFreeVoice)
  const setHandsFreeVoice = useComposerUi((state) => state.setHandsFreeVoice)
  const setVoiceEnergy = useComposerUi((state) => state.setVoiceEnergy)
  const compareTarget = useComposerUi((state) => state.compareTarget)
  const setCompareTarget = useComposerUi((state) => state.setCompareTarget)
  const ephemeralMode = useComposerUi((state) => state.ephemeralMode)
  const setEphemeralMode = useComposerUi((state) => state.setEphemeralMode)
  const pendingPresetId = useComposerUi((state) => state.pendingPresetId)
  const setPendingPresetId = useComposerUi((state) => state.setPendingPresetId)
  const systemPromptPresets = useSettings((state) => state.systemPromptPresets)
  const sessionPresetId = useChatStore((state) =>
    sessionId !== null ? state.sessionCache[sessionId]?.systemPromptPresetId ?? null : null
  )
  const activePresetId = sessionId !== null ? sessionPresetId : pendingPresetId
  const activePreset = systemPromptPresets.find((preset) => preset.id === activePresetId) ?? null
  const compareOptions = listConfiguredModelOptions().filter(
    (opt) => opt.apiId !== activeConfig.id || opt.model !== activeConfig.model
  )
  const hasPlusSheetAction =
    hasAttachmentAction || showThinking || showSearch || compareOptions.length > 0
  const detectedUrl = useMemo(() => {
    const found = extractFirstUrl(text)
    if (!found || dismissedUrls.includes(found.url)) {
      return null
    }
    return found
  }, [text, dismissedUrls])
  const slashOpen =
    !voiceMode && text.startsWith('/') && !text.includes('\n') && !text.includes(' ')
  const slashItems = useMemo(
    () => (slashOpen ? buildSlashItems(text.slice(1), systemPromptPresets, t, sessionId !== null) : []),
    [slashOpen, text, systemPromptPresets, t, sessionId]
  )
  const [composerFocused, setComposerFocused] = useState(false)

  useEffect(() => {
    setSlashIndex(0)
  }, [text])

  useEffect(
    () => () => {
      setVoiceMode(false)
      setAttachmentSheetOpen(false)
      setModelSheetOpen(false)
    },
    [setVoiceMode, setAttachmentSheetOpen, setModelSheetOpen]
  )

  useLayoutEffect(() => {
    const toggles = togglesRef.current
    if (!toggles) {
      return
    }

    const updateLabels = () => {
      toggles.classList.remove(styles.collapsedToggles)
      toggles.classList.toggle(styles.collapsedToggles, toggles.scrollWidth > toggles.clientWidth)
    }

    updateLabels()
    const observer = new ResizeObserver(updateLabels)
    observer.observe(toggles)
    return () => observer.disconnect()
  }, [t, hasToggles])

  const acceptFiles = (files: File[]) => {
    if (files.length === 0 || useChatStore.getState().importingHistory || !ensureApiKey()) {
      return
    }
    if (!capabilities.files) {
      const localOnly = capabilities.vision && files.every((file) => file.type.startsWith('image/') || isLocallyParseableFile(file))
      if (!localOnly) {
        showToast({ key: capabilities.vision ? 'attachmentImageOnly' : 'attachmentUnsupportedProtocol', type: 'error' })
        return
      }
    }
    const error = addDraftFiles(sessionId, files, getActiveApiKey())
    if (error) {
      showToast(error)
    }
  }

  /** 移动端附件面板：相机/相册/文件分别切换到对应的 accept 后复用同一个 file input。 */
  const pickAttachment = (kind: AttachmentPick) => {
    setAttachmentSheetOpen(false)
    if (!ensureApiKey()) {
      return
    }
    const input = fileInputRef.current
    if (!input) {
      return
    }
    if (kind === 'camera') {
      input.setAttribute('accept', 'image/*')
      input.setAttribute('capture', 'environment')
    } else if (kind === 'photos') {
      input.setAttribute('accept', 'image/*')
      input.removeAttribute('capture')
    } else {
      input.setAttribute('accept', ACCEPT)
      input.removeAttribute('capture')
    }
    input.click()
  }
  const retryFile = useCallback(
    (id: string) => {
      if (!useChatStore.getState().importingHistory && ensureApiKey()) {
        retryDraftAttachment(sessionId, id, getActiveApiKey())
      }
    },
    [sessionId]
  )
  const removeFile = useCallback(
    (id: string) => {
      if (!useChatStore.getState().importingHistory) {
        removeDraftAttachment(sessionId, id)
      }
    },
    [sessionId]
  )
  const dragging = useFileDrop(acceptFiles)

  const vadFinishPendingRef = useRef(false)
  /** 转写结果插入到光标处，并把光标移到插入内容之后；免提模式下自动发送 */
  const voice = useVoiceInput((transcript) => {
    const textarea = textareaRef.current
    const current = getDraft(sessionId).text
    const start = textarea?.selectionStart ?? current.length
    const end = textarea?.selectionEnd ?? current.length
    const nextText = current.slice(0, start) + transcript + current.slice(end)
    setText(nextText)
    if (useComposerUi.getState().handsFreeVoice && nextText.trim()) {
      window.setTimeout(() => {
        if (prepareDraftMessage(getDraft(sessionId), useUploads.getState().tasks) && ensureApiKey()) {
          sendMessage(sessionId)
        }
      }, 60)
      return
    }
    requestAnimationFrame(() => {
      textarea?.focus({ preventScroll: true })
      textarea?.setSelectionRange(start + transcript.length, start + transcript.length)
    })
  })

  useEffect(() => {
    if (voice.status !== 'recording') {
      setVoiceEnergy(0)
      vadFinishPendingRef.current = false
      return
    }
    const vad = new VadTracker()
    const samples = new Uint8Array(256)
    let raf = 0
    const tick = () => {
      const analyser = voice.getAnalyser()
      if (analyser) {
        if (samples.length !== analyser.fftSize) {
          analyser.fftSize = Math.min(256, analyser.fftSize)
        }
        analyser.getByteTimeDomainData(samples)
        const energy = computeRmsEnergy(samples)
        setVoiceEnergy(energy)
        if (useComposerUi.getState().handsFreeVoice && !vadFinishPendingRef.current) {
          const ev = vad.step(
            energy,
            performance.now(),
            useReadAloud.getState().status === 'playing'
          )
          if (ev === 'barge_in') {
            stopReadAloud()
          } else if (ev === 'speech_end') {
            vadFinishPendingRef.current = true
            void voice.finish()
            return
          }
        }
      }
      raf = requestAnimationFrame(tick)
    }
    raf = requestAnimationFrame(tick)
    return () => {
      cancelAnimationFrame(raf)
      setVoiceEnergy(0)
    }
  }, [voice, setVoiceEnergy])

  // 欢迎页导入后会话 ID 不变，不能依赖卸载取消语音；订阅开始事件也覆盖快速完成的导入。
  const cancelVoice = voice.cancel
  useEffect(
    () =>
      useChatStore.subscribe((state, previous) => {
        if (state.importingHistory && !previous.importingHistory) {
          cancelVoice()
        }
      }),
    [cancelVoice]
  )

  // 移动端录音时用频谱替代输入框内容
  const recording = voice.status === 'recording'
  const showMobileSearchChip = isMobile && showSearch && search
  const hasContextChips = Boolean(compareTarget || activePreset || detectedUrl || showMobileSearchChip)
  const currentEffort: 'off' | 'low' | 'medium' | 'high' =
    showThinking && thinking ? reasoningEffort : 'off'

  useLayoutEffect(() => {
    if (!isMobile || voiceMode) {
      setMobileMultiline(false)
      return
    }
    if (attachments.length > 0 || hasContextChips || text.includes('\n')) {
      setMobileMultiline(true)
      return
    }
    if (text.trim() === '') {
      setMobileMultiline(false)
      return
    }
    const scrollHeight = mirrorRef.current?.scrollHeight ?? 0
    if (scrollHeight > 44) {
      setMobileMultiline(true)
    } else if (text.length <= 10 && scrollHeight <= 40) {
      setMobileMultiline(false)
    }
  }, [text, isMobile, voiceMode, attachments.length, hasContextChips])

  const mobileExpanded = isMobile && (mobileMultiline || attachments.length > 0 || hasContextChips)
  const mobileSingleRow = isMobile && !mobileExpanded

  // 排队、上传中或上传失败的附件都留在输入框，全部上传成功后才能发送
  const canSend = !importingHistory && !streaming && voice.status === 'idle' && draftReady

  const handleSlashSelect = (item: SlashActionItem) => {
    setText('')
    if (item.kind === 'preset') {
      if (sessionId === null) {
        setPendingPresetId(item.preset.id)
      } else {
        setSessionPreset(sessionId, item.preset.id)
      }
      textareaRef.current?.focus()
      return
    }
    if (item.id === 'ghost') {
      if (sessionId !== null) {
        newChat()
        useComposerUi.getState().setEphemeralMode(true)
      } else {
        setEphemeralMode(!ephemeralMode)
      }
      return
    }
    if (item.id === 'compare') {
      if (compareOptions.length === 0) {
        showToast({ key: 'compareNeedTwoModels' })
      } else {
        setComparePickerOpen(true)
      }
      return
    }
    if (item.id === 'compact' && sessionId !== null) {
      showToast({ key: 'compactingHistory' })
      void compactSessionHistory(sessionId).then((ok) => {
        if (ok) {
          showToast({ key: 'compactedDone' })
        }
      })
    }
  }

  const handleReadUrl = async () => {
    if (!detectedUrl || readingUrl) {
      return
    }
    setReadingUrl(true)
    try {
      const page = await readWebPage(detectedUrl.url)
      if (!page.text) {
        showToast({ key: 'readUrlFailed', type: 'error' })
      } else {
        const snippet = page.text.slice(0, 3500)
        const title = page.title || detectedUrl.host
        setText(`${text.trim()}\n\n[${title}](${detectedUrl.url})\n${snippet}`)
        setDismissedUrls((prev) => [...prev, detectedUrl.url])
        showToast({ key: 'readUrlAdded', params: { title } })
      }
    } catch {
      showToast({ key: 'readUrlFailed', type: 'error' })
    } finally {
      setReadingUrl(false)
    }
  }

  const send = () => {
    if (
      useChatStore.getState().importingHistory ||
      voice.status !== 'idle' ||
      !prepareDraftMessage(getDraft(sessionId), useUploads.getState().tasks)
    ) {
      return
    }
    // 文本与上传完成态由提交动作读取最新快照，不使用上一次渲染的草稿。
    if (!ensureApiKey() || !sendMessage(sessionId)) {
      return
    }
    stopReadAloud()
    triggerNativeHaptic('light')
    if (isMobile) {
      textareaRef.current?.blur()
    } else {
      textareaRef.current?.focus()
    }
  }

  const voiceStatusText =
    voice.status === 'recording'
      ? t('voiceStatusListening')
      : voice.status === 'transcribing'
        ? t('voiceStatusProcessing')
        : t('voiceStatusReady')

  return (
    <div className={styles.host}>
      {slashOpen ? (
        <SlashMenu
          items={slashItems}
          activeIndex={Math.min(slashIndex, Math.max(0, slashItems.length - 1))}
          onSelect={handleSlashSelect}
        />
      ) : null}
      {isMobile && voiceMode ? (
        <div className={styles.voiceDockWrap}>
          <div className={styles.voiceMetaRow}>
            <span className={styles.voiceStatus}>{voiceStatusText}</span>
            <button
              type="button"
              className={clsx(styles.voiceHandsFreePill, handsFreeVoice && styles.selected)}
              aria-pressed={handsFreeVoice}
              onClick={() => {
                const next = !handsFreeVoice
                setHandsFreeVoice(next)
                if (next && voice.status === 'idle' && voice.available) {
                  void voice.start()
                } else if (!next && voice.status === 'recording') {
                  voice.cancel()
                }
              }}
            >
              {t('handsFreeVoice')}
            </button>
          </div>
          <div className={styles.voiceDock}>
            <div className={styles.voiceInputPill}>
              {hasPlusSheetAction ? (
                <button
                  type="button"
                  className={styles.nativeIconButton}
                  aria-label={t('uploadFile')}
                  aria-expanded={attachmentSheetOpen}
                  aria-haspopup="dialog"
                  onClick={() => {
                    setAttachmentSheetOpen(!attachmentSheetOpen)
                  }}
                >
                  <IconPlus />
                </button>
              ) : null}
              <button
                type="button"
                className={styles.voicePillPrompt}
                onClick={() => {
                  voice.cancel()
                  setVoiceMode(false)
                  requestAnimationFrame(() => textareaRef.current?.focus({ preventScroll: true }))
                }}
              >
                {t('voiceInputPlaceholder')}
              </button>
            </div>
            <button
              type="button"
              className={clsx(
                styles.voiceMicCircle,
                recording && styles.voiceMicRecording
              )}
              aria-label={t('holdToTalk')}
              data-recording={recording ? 'true' : undefined}
              aria-disabled={!voice.available}
              onPointerDown={(event) => {
                if (!voice.available) {
                  return
                }
                if (useComposerUi.getState().handsFreeVoice) {
                  if (voice.status === 'recording') {
                    void voice.finish()
                  } else if (voice.status === 'idle') {
                    void voice.start()
                  }
                  return
                }
                event.currentTarget.setPointerCapture(event.pointerId)
                void voice.start()
              }}
              onPointerUp={() => {
                if (!useComposerUi.getState().handsFreeVoice && voice.status === 'recording') {
                  void voice.finish()
                }
              }}
              onPointerCancel={() => {
                if (!useComposerUi.getState().handsFreeVoice) {
                  voice.cancel()
                }
              }}
            >
              {voice.available ? <IconMic /> : <IconMicOff />}
            </button>
            <button
              type="button"
              className={styles.voiceExitCircle}
              aria-label={t('switchToKeyboard')}
              onClick={() => {
                voice.cancel()
                setVoiceMode(false)
                requestAnimationFrame(() => textareaRef.current?.focus())
              }}
            >
              <IconX />
            </button>
          </div>
        </div>
      ) : (
      <div
        ref={wrapperRef}
        className={clsx(
          styles.wrapper,
          sessionId === null ? styles.home : styles.session,
          isMobile && hasToggles && styles.withToggles,
          mobileSingleRow && styles.mobileSingleRow,
          mobileExpanded && styles.mobileExpanded,
          composerFocused && styles.isFocused,
          isMobile && voiceMode && styles.voiceMode
        )}
        onClick={(event) => {
          if (event.target === event.currentTarget) {
            textareaRef.current?.focus({ preventScroll: true })
          }
        }}
      >
        {hasContextChips ? (
          <div className={styles.contextChips}>
            {showMobileSearchChip ? (
              <div className={styles.contextChip}>
                <IconGlobe width={13} height={13} />
                <span className={styles.contextChipLabel}>{t('search')}</span>
                <button
                  type="button"
                  className={styles.contextChipClose}
                  aria-label={t('close')}
                  onClick={() => setSearch(false)}
                >
                  <IconX width={12} height={12} />
                </button>
              </div>
            ) : null}
            {activePreset ? (
              <div className={styles.contextChip}>
                <IconSparkles width={13} height={13} />
                <span className={styles.contextChipLabel}>{activePreset.name}</span>
                <button
                  type="button"
                  className={styles.contextChipClose}
                  aria-label={t('close')}
                  onClick={() =>
                    sessionId === null ? setPendingPresetId(null) : setSessionPreset(sessionId, null)
                  }
                >
                  <IconX width={12} height={12} />
                </button>
              </div>
            ) : null}
            {compareTarget ? (
              <div className={styles.contextChip}>
                <IconColumns width={13} height={13} />
                <span className={styles.contextChipLabel}>
                  {t('compareBadge', { model: compareTarget.model })}
                </span>
                <button
                  type="button"
                  className={styles.contextChipClose}
                  aria-label={t('close')}
                  onClick={() => setCompareTarget(null)}
                >
                  <IconX width={12} height={12} />
                </button>
              </div>
            ) : null}
            {detectedUrl ? (
              <div className={styles.contextChip}>
                <IconLink width={13} height={13} />
                <span
                  className={styles.contextChipLabel}
                  onClick={() => {
                    void handleReadUrl()
                  }}
                >
                  {t('readUrlPill', { host: detectedUrl.host })}
                </span>
                <button
                  type="button"
                  className={styles.contextChipClose}
                  aria-label={t('close')}
                  onClick={() => setDismissedUrls((prev) => [...prev, detectedUrl.url])}
                >
                  <IconX width={12} height={12} />
                </button>
              </div>
            ) : null}
          </div>
        ) : null}
        <DraftAttachments items={attachments} onRetry={retryFile} onRemove={removeFile} />
        <div className={styles.mobileBody}>
          <div className={styles.textareaWrapper}>
            <textarea
              ref={textareaRef}
              className={clsx(styles.textarea, (recording || voiceMode) && isMobile && styles.textareaHidden)}
              placeholder={isMobile ? t('chatInputPlaceholderMobile') : t('chatInputPlaceholderChat')}
              rows={mobileSingleRow ? 1 : 2}
              // 移动端不自动聚焦，避免一打开就弹出键盘
              autoFocus={!isMobile}
              disabled={importingHistory}
              value={text}
              onChange={(event) => setText(event.target.value)}
              onFocus={() => setComposerFocused(true)}
              onBlur={() => setComposerFocused(false)}
              onMouseDown={(event) => {
                // 首次点击时手动聚焦，避免 Safari 把整个页面滚到输入框位置。
                if (isMobile && event.button === 0 && document.activeElement !== event.currentTarget) {
                  event.preventDefault()
                  event.currentTarget.focus({ preventScroll: true })
                }
              }}
              onKeyDown={(event) => {
                if (slashOpen && slashItems.length > 0) {
                  if (event.key === 'ArrowDown') {
                    event.preventDefault()
                    setSlashIndex((i) => (i + 1) % slashItems.length)
                    return
                  }
                  if (event.key === 'ArrowUp') {
                    event.preventDefault()
                    setSlashIndex((i) => (i - 1 + slashItems.length) % slashItems.length)
                    return
                  }
                  if ((event.key === 'Enter' || event.key === 'Tab') && !event.nativeEvent.isComposing) {
                    event.preventDefault()
                    handleSlashSelect(slashItems[Math.min(slashIndex, slashItems.length - 1)])
                    return
                  }
                  if (event.key === 'Escape') {
                    event.preventDefault()
                    setText('')
                    return
                  }
                }
                if (event.key === 'Enter' && !event.shiftKey && !event.nativeEvent.isComposing) {
                  event.preventDefault()
                  send()
                }
              }}
              onPaste={(event) => {
                const files = Array.from(event.clipboardData.files)
                if (files.length > 0) {
                  event.preventDefault()
                  acceptFiles(files)
                }
              }}
            />
            {recording && isMobile ? <Spectrum getAnalyser={voice.getAnalyser} /> : null}
            <div ref={mirrorRef} className={styles.mirror} aria-hidden>
              {`${text}\n`}
            </div>
          </div>
          <div className={styles.functionRow}>
            {isMobile && hasPlusSheetAction ? (
              <div className={styles.leading}>
                <button
                  type="button"
                  className={styles.nativeIconButton}
                  aria-label={t('uploadFile')}
                  aria-expanded={attachmentSheetOpen}
                  aria-haspopup="dialog"
                  onClick={() => {
                    setAttachmentSheetOpen(!attachmentSheetOpen)
                  }}
                >
                  <IconPlus />
                </button>
              </div>
            ) : null}
            {!isMobile ? (
              <div ref={togglesRef} className={styles.toggles}>
                <ModelSwitcher disabled={streaming || importingHistory} />
                {showThinking ? (
                  <Tooltip content={t('deactivatedThinkTooltip')}>
                    <button
                      type="button"
                      className={clsx(styles.toggle, thinking && styles.selected)}
                      aria-label={t('thinkingSwitch')}
                      aria-pressed={thinking}
                      onClick={() => {
                        triggerNativeHaptic('light')
                        setThinking(!thinking)
                      }}
                    >
                      <ThinkingGauge className={styles.desktopGauge} effort={currentEffort} />
                      <span className={styles.toggleLabel}>{t('thinkingSwitch')}</span>
                    </button>
                  </Tooltip>
                ) : null}
                {showSearch ? (
                  <Tooltip content={t('deactivatedSearchTooltip')}>
                    <button
                      type="button"
                      className={clsx(styles.toggle, search && styles.selected)}
                      aria-label={t('search')}
                      aria-pressed={search}
                      onClick={() => {
                        triggerNativeHaptic('light')
                        setSearch(!search)
                      }}
                    >
                      <IconGlobe className={styles.desktopGlobe} />
                      <span className={styles.toggleLabel}>{t('search')}</span>
                    </button>
                  </Tooltip>
                ) : null}
                {compareOptions.length > 0 ? (
                  <Tooltip content={t('compareModels')}>
                    <button
                      type="button"
                      className={clsx(styles.toggle, compareTarget && styles.selected)}
                      aria-label={t('compareModels')}
                      aria-pressed={Boolean(compareTarget)}
                      onClick={() => {
                        if (compareTarget) {
                          setCompareTarget(null)
                        } else {
                          setComparePickerOpen(true)
                        }
                      }}
                    >
                      <IconColumns className={styles.desktopGlobe} />
                      <span className={styles.toggleLabel}>{t('compareModels')}</span>
                    </button>
                  </Tooltip>
                ) : null}
              </div>
            ) : null}
            <div className={styles.right}>
              {isMobile ? (
                <>
                  <button
                    type="button"
                    className={clsx(styles.gaugeButton, currentEffort !== 'off' && styles.gaugeActive)}
                    aria-label={t('modelAndEffort')}
                    aria-expanded={modelSheetOpen}
                    aria-haspopup="dialog"
                    data-effort={currentEffort}
                    data-model={activeConfig.model}
                    onClick={() => {
                      triggerNativeHaptic('light')
                      setModelSheetOpen(true)
                    }}
                  >
                    <ThinkingGauge effort={currentEffort} />
                  </button>
                  {recording || (!canSend && !streaming) ? (
                    <button
                      type="button"
                      className={clsx(styles.nativeIconButton, recording && styles.micRecording)}
                      aria-label={recording ? t('voiceInputStop') : t('voiceInput')}
                      data-recording={recording ? 'true' : undefined}
                      onClick={() => {
                        if (recording) {
                          void voice.toggle()
                          return
                        }
                        if (!ensureApiKey()) {
                          return
                        }
                        if (voice.available) {
                          void voice.toggle()
                        } else {
                          setVoiceMode(true)
                        }
                      }}
                    >
                      <IconMic />
                    </button>
                  ) : null}
                  {streaming && sessionId ? (
                    <button
                      type="button"
                      className={styles.sendButton}
                      aria-label={t('chatInputStopButtonTooltip')}
                      onClick={() => {
                        stopReadAloud()
                        stopReply(sessionId)
                      }}
                    >
                      <IconStop />
                    </button>
                  ) : canSend ? (
                    <button
                      type="button"
                      className={styles.sendButton}
                      aria-label={t('send')}
                      onClick={send}
                    >
                      <IconArrowUp />
                    </button>
                  ) : (
                    <button
                      type="button"
                      className={styles.sendButton}
                      aria-label={t('startVoice')}
                      onClick={() => {
                        if (voice.status === 'idle' && ensureApiKey()) {
                          setVoiceMode(true)
                        }
                      }}
                    >
                      <IconVoiceBars />
                    </button>
                  )}
                </>
              ) : (
                <>
                  <VoiceButton
                    status={voice.status}
                    disabled={!voice.available}
                    seconds={voice.seconds}
                    onClick={() => {
                      if (
                        voice.status !== 'idle' ||
                        (!useChatStore.getState().importingHistory && ensureApiKey())
                      ) {
                        void voice.toggle()
                      }
                    }}
                  />
                  {hasAttachmentAction ? (
                    <IconButton
                      size="m"
                      tone="primary"
                      icon={<IconPaperclip className={styles.desktopIcon} />}
                      tooltip={t('uploadFile')}
                      disabled={importingHistory}
                      onClick={() => ensureApiKey() && fileInputRef.current?.click()}
                    />
                  ) : null}
                  {streaming && sessionId ? (
                    <button
                      type="button"
                      className={styles.sendButton}
                      aria-label={t('chatInputStopButtonTooltip')}
                      onClick={() => {
                        stopReadAloud()
                        stopReply(sessionId)
                      }}
                    >
                      <IconStop />
                    </button>
                  ) : (
                    <button
                      type="button"
                      className={clsx(styles.sendButton, !canSend && styles.disabled)}
                      aria-label={t('send')}
                      disabled={!canSend}
                      onClick={send}
                    >
                      <IconArrowUp />
                    </button>
                  )}
                </>
              )}
            </div>
          </div>
        </div>
      </div>
      )}
      <input
        ref={fileInputRef}
        type="file"
        multiple
        hidden
        accept={ACCEPT}
        onChange={(event) => {
          acceptFiles(Array.from(event.target.files ?? []))
          event.target.value = ''
        }}
      />
      <AttachmentSheet
        open={attachmentSheetOpen}
        onClose={() => setAttachmentSheetOpen(false)}
        onPick={pickAttachment}
        showThinking={showThinking}
        thinking={thinking}
        onToggleThinking={() => {
          setThinking(!thinking)
          setAttachmentSheetOpen(false)
        }}
        showSearch={showSearch}
        search={search}
        onToggleSearch={() => {
          setSearch(!search)
          setAttachmentSheetOpen(false)
        }}
        showCompare={compareOptions.length > 0}
        comparing={Boolean(compareTarget)}
        onToggleCompare={() => {
          setAttachmentSheetOpen(false)
          if (compareTarget) {
            setCompareTarget(null)
          } else {
            setComparePickerOpen(true)
          }
        }}
      />
      <ModelEffortSheet open={modelSheetOpen} onClose={() => setModelSheetOpen(false)} />
      {comparePickerOpen ? (
        <Modal
          closable
          title={t('compareSelectTarget')}
          onClose={() => setComparePickerOpen(false)}
        >
          <div className={styles.compareModalList}>
            {compareOptions.map((opt) => (
              <button
                key={`${opt.apiId}:${opt.model}`}
                type="button"
                className={styles.compareModalOption}
                onClick={() => {
                  setCompareTarget({ apiId: opt.apiId, model: opt.model })
                  setComparePickerOpen(false)
                }}
              >
                <span>{opt.model}</span>
                <span className={styles.compareModalSub}>{opt.apiName}</span>
              </button>
            ))}
          </div>
        </Modal>
      ) : null}
      {dragging ? <DragMask /> : null}
    </div>
  )
}
