import clsx from 'clsx'
import { memo, useCallback, useEffect, useLayoutEffect, useRef, useState } from 'react'
import {
  IconArrowUp,
  IconGlobe,
  IconKeyboard,
  IconMic,
  IconPaperclip,
  IconPlus,
  IconStop,
  IconVoiceBars,
} from '../base/referenceIcons.js'
import { ThinkingGauge } from '../base/ThinkingGauge.js'
import {
  getActiveApiKey,
  setSearch,
  setThinking,
  useSettings,
} from '../../services/settings.js'
import { useIsMobile } from '../../app/viewport.js'
import { sendMessage, stopReply, useChatStore } from '../../services/chat/store.js'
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
import { stopReadAloud } from '../../services/speech/readAloud.js'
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
  const wrapperRef = useRef<HTMLDivElement>(null)
  const blurTimerRef = useRef<number | null>(null)
  const togglesRef = useRef<HTMLDivElement>(null)
  const [attachmentSheetOpen, setAttachmentSheetOpen] = useState(false)
  const voiceMode = useComposerUi((state) => state.voiceMode)
  const setVoiceMode = useComposerUi((state) => state.setVoiceMode)
  const [composerFocused, setComposerFocused] = useState(false)

  useEffect(() => () => setVoiceMode(false), [setVoiceMode])
  useEffect(
    () => () => {
      if (blurTimerRef.current !== null) {
        window.clearTimeout(blurTimerRef.current)
      }
    },
    []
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

  /** 转写结果插入到光标处，并把光标移到插入内容之后 */
  const voice = useVoiceInput((transcript) => {
    const textarea = textareaRef.current
    const current = getDraft(sessionId).text
    const start = textarea?.selectionStart ?? current.length
    const end = textarea?.selectionEnd ?? current.length
    setText(current.slice(0, start) + transcript + current.slice(end))
    requestAnimationFrame(() => {
      textarea?.focus({ preventScroll: true })
      textarea?.setSelectionRange(start + transcript.length, start + transcript.length)
    })
  })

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
  const compact =
    isMobile &&
    sessionId !== null &&
    !composerFocused &&
    text === '' &&
    attachments.length === 0 &&
    voice.status === 'idle' &&
    !voiceMode &&
    !streaming &&
    !importingHistory

  // 排队、上传中或上传失败的附件都留在输入框，全部上传成功后才能发送
  const canSend = !importingHistory && !streaming && voice.status === 'idle' && draftReady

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

  return (
    <div
      ref={wrapperRef}
      className={clsx(
        styles.wrapper,
        sessionId === null ? styles.home : styles.session,
        isMobile && hasToggles && styles.withToggles,
        compact && styles.compact,
        compact && hasAttachmentAction && styles.withAttachment,
        composerFocused && styles.isFocused,
        isMobile && voiceMode && styles.voiceMode
      )}
      onClick={(event) => {
        if (event.target === event.currentTarget) {
          textareaRef.current?.focus({ preventScroll: true })
        }
      }}
    >
      <DraftAttachments items={attachments} onRetry={retryFile} onRemove={removeFile} />
      <div className={styles.textareaWrapper}>
        <textarea
          ref={textareaRef}
          className={clsx(styles.textarea, (recording || voiceMode) && isMobile && styles.textareaHidden)}
          placeholder={isMobile ? t('chatInputPlaceholderMobile') : t('chatInputPlaceholderChat')}
          rows={2}
          // 移动端不自动聚焦，避免一打开就弹出键盘
          autoFocus={!isMobile}
          disabled={importingHistory}
          value={text}
          onChange={(event) => setText(event.target.value)}
          onFocus={() => {
            if (blurTimerRef.current !== null) {
              window.clearTimeout(blurTimerRef.current)
              blurTimerRef.current = null
            }
            setComposerFocused(true)
          }}
          onBlur={() => {
            // 移动端失焦会立即把输入区收成紧凑胶囊。若用户点的是同一输入区里的 +、麦克风、
            // 思考/搜索或发送按钮，先延迟收拢，让这次点击落在原按钮上；焦点回到输入区则取消。
            if (blurTimerRef.current !== null) {
              window.clearTimeout(blurTimerRef.current)
            }
            blurTimerRef.current = window.setTimeout(() => {
              blurTimerRef.current = null
              const active = document.activeElement
              if (!(active instanceof Node) || !wrapperRef.current?.contains(active)) {
                setComposerFocused(false)
              }
            }, 140)
          }}
          onMouseDown={(event) => {
            // 首次点击时手动聚焦，避免 Safari 把整个页面滚到输入框位置。
            if (isMobile && event.button === 0 && document.activeElement !== event.currentTarget) {
              event.preventDefault()
              event.currentTarget.focus({ preventScroll: true })
            }
          }}
          onKeyDown={(event) => {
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
        {voiceMode && isMobile ? (
          <button
            type="button"
            className={clsx(styles.holdToTalk, voice.status === 'recording' && styles.holdToTalkActive)}
            onPointerDown={(event) => {
              event.currentTarget.setPointerCapture(event.pointerId)
              void voice.start()
            }}
            onPointerUp={() => {
              void voice.finish()
              setVoiceMode(false)
            }}
            onPointerCancel={() => {
              voice.cancel()
              setVoiceMode(false)
            }}
          >
            {t('holdToTalk')}
          </button>
        ) : null}
        {recording && isMobile ? <Spectrum getAnalyser={voice.getAnalyser} /> : null}
        <div className={styles.mirror} aria-hidden>
          {`${text}\n`}
        </div>
      </div>
      <div className={styles.functionRow}>
        {isMobile && hasAttachmentAction ? (
          <div className={styles.leading}>
            <button
              type="button"
              className={styles.nativeIconButton}
              aria-label={t('uploadFile')}
              aria-expanded={attachmentSheetOpen}
              aria-haspopup="dialog"
              onClick={() => {
                if (ensureApiKey()) {
                  setAttachmentSheetOpen((open) => !open)
                }
              }}
            >
              <IconPlus />
            </button>
          </div>
        ) : null}
        {isMobile ? (
          <div className={styles.mobileTools}>
            {!voiceMode && showThinking ? (
              <Tooltip content={t('deactivatedThinkTooltip')}>
                <button
                  type="button"
                  className={clsx(styles.gaugeButton, thinking && styles.gaugeActive)}
                  aria-label={t('thinkingSwitch')}
                  aria-pressed={thinking}
                  onClick={() => {
                    triggerNativeHaptic('light')
                    setThinking(!thinking)
                  }}
                >
                  <ThinkingGauge />
                </button>
              </Tooltip>
            ) : null}
            {!voiceMode && showSearch ? (
              <Tooltip content={t('deactivatedSearchTooltip')}>
                <button
                  type="button"
                  className={clsx(styles.globeToggle, search && styles.selected)}
                  aria-label={t('search')}
                  aria-pressed={search}
                  onClick={() => {
                    triggerNativeHaptic('light')
                    setSearch(!search)
                  }}
                >
                  <IconGlobe />
                </button>
              </Tooltip>
            ) : null}
          </div>
        ) : (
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
                  <ThinkingGauge className={styles.desktopGauge} />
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
          </div>
        )}
        <div className={styles.right}>
          {isMobile && voiceMode ? (
            <button
              type="button"
              className={styles.nativeIconButton}
              aria-label={t('switchToKeyboard')}
              onClick={() => {
                voice.cancel()
                setVoiceMode(false)
                requestAnimationFrame(() => textareaRef.current?.focus())
              }}
            >
              <IconKeyboard />
            </button>
          ) : isMobile ? (
            <>
              <button
                type="button"
                className={styles.nativeIconButton}
                aria-label={t('voiceInput')}
                aria-disabled={!voice.available}
                onClick={() => {
                  if (voice.available && voice.status === 'idle' && ensureApiKey()) {
                    setVoiceMode(true)
                  }
                }}
              >
                <IconMic />
              </button>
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
                  aria-disabled={!voice.available}
                  onClick={() => {
                    if (voice.available && voice.status === 'idle' && ensureApiKey()) {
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
        </div>
      </div>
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
      />
      {dragging ? <DragMask /> : null}
    </div>
  )
}
