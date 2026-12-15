import { useTranslate } from '../../i18n/index.js'
import clsx from 'clsx'
import { memo, useState } from 'react'
import { IconEllipsisOutline16, IconRefreshOutline16, IconWarningOutline16 } from '../base/icons.js'
import { IconBookmark, IconBranch, IconShareCard, IconSparkles } from '../base/referenceIcons.js'
import { describeReply } from '../../services/chat/describe.js'
import { canContinueReply } from '../../services/chat/reply.js'
import { estimateUsageCost, formatEstimatedCost } from '../../services/chat/pricing.js'
import {
  continueReply,
  forkSessionFromMessage,
  regenerateReply,
  toggleBookmarkMessage,
  useChatStore,
} from '../../services/chat/store.js'
import { listConfiguredModelOptions } from '../../services/settings.js'
import { stopReadAloud } from '../../services/speech/readAloud.js'
import type { AssistantMessage as AssistantMessageType } from '../../services/chat/types.js'
import { openSettings } from '../settings/settingsDialogState.js'
import { IconButton } from '../base/IconButton.js'
import { Button } from '../base/Button.js'
import { Menu, type MenuOption } from '../base/Menu.js'
import { Modal } from '../base/Modal.js'
import { Markdown } from '../markdown/Markdown.js'
import { SiteThumbnails } from '../search/SiteLogo.js'
import { toggleSearchPanel, useSearchPanel } from '../search/searchPanelState.js'
import { ReadAloudButton } from './ReadAloudButton.js'
import { CopyButton } from './CopyButton.js'
import { ReplyArea } from './ReplyArea.js'
import { ShareCardModal } from './ShareCardModal.js'
import { useReplyView } from './useReplyView.js'
import {
  BranchSwitcher,
  type MessageVersions,
  type SelectMessageVersion,
} from './BranchSwitcher.js'
import styles from './AssistantMessage.module.css'


export const AssistantMessage = memo(function AssistantMessage({
  sessionId,
  message,
  questionText = '',
  isLast,
  streaming,
  busy,
  versions,
  hideModelMeta = false,
  onSelectVersion,
}: {
  sessionId: string
  message: AssistantMessageType
  questionText?: string
  isLast: boolean
  streaming: boolean
  busy: boolean
  versions: MessageVersions
  hideModelMeta?: boolean
  onSelectVersion: SelectMessageVersion
}) {
  const t = useTranslate()
  const [modelPickerOpen, setModelPickerOpen] = useState(false)
  const [shareOpen, setShareOpen] = useState(false)
  const sessionTitle = useChatStore(
    (state) => state.sessions.find((s) => s.id === sessionId)?.title ?? t('appName')
  )
  const view = useReplyView(message, streaming)
  const panelEntry = useSearchPanel((state) => state.entry)
  const notice = streaming ? null : describeReply(message)
  // 安全拒绝：已下发的思考与正文按协议丢弃，只显示模板答复。
  const refused = message.stopReason === 'refusal'
  const answer = refused ? null : view.answer
  const responseText = [answer?.text, notice?.presentation === 'response' ? notice.text : null]
    .filter(Boolean)
    .join('\n\n')
  const copyText = responseText || notice?.text
  const waiting = streaming && view.steps.length === 0 && !view.answer && !message.thinking
  const summaryEntry = `${message.id}-summary`
  const estimatedCost = estimateUsageCost(message.model, message.usage)
  const modelOptions = listConfiguredModelOptions().filter(
    (opt) => opt.model !== message.model || opt.apiId !== message.apiConfigId
  )
  const moreOptions: MenuOption[] = [
    ...(modelOptions.length > 0 && !busy && !refused
      ? [
          {
            key: 'retryModel',
            label: t('regenerateWithModel'),
            icon: <IconSparkles width={16} height={16} />,
            onSelect: () => setModelPickerOpen(true),
          },
        ]
      : []),
    ...(busy
      ? []
      : [
          {
            key: 'fork',
            label: t('forkFromHere'),
            icon: <IconBranch width={16} height={16} />,
            onSelect: () => forkSessionFromMessage(sessionId, message.id),
          },
          {
            key: 'bookmark',
            label: message.bookmarked ? t('unbookmarkMessage') : t('bookmarkMessage'),
            icon: <IconBookmark width={16} height={16} />,
            onSelect: () => toggleBookmarkMessage(sessionId, message.id),
          },
        ]),
    ...(copyText && !refused
      ? [
          {
            key: 'share',
            label: t('shareCard'),
            icon: <IconShareCard width={16} height={16} />,
            onSelect: () => setShareOpen(true),
          },
        ]
      : []),
  ]
  return (
    <div className={styles.message}>
      {refused ? null : (
        <ReplyArea
          message={message}
          view={view}
          streaming={streaming}
          hasResponse={!!responseText}
        />
      )}
      {answer ? (
        <Markdown
          className="ds-assistant-message-main-content"
          content={answer.markdown}
          loading={streaming}
          cacheKey={message.id}
          disableLink={false}
          sources={view.sources}
        />
      ) : null}
      {waiting ? (
        <div className={styles.waiting}>
          <span className={styles.waitingDot} />
        </div>
      ) : null}
      {notice?.presentation === 'response' ? (
        <Markdown
          className="ds-assistant-message-main-content"
          content={notice.text}
          loading={false}
          cacheKey={`${message.id}-template`}
          disableLink={false}
        />
      ) : notice ? (
        <div className={styles.notice}>
          <IconWarningOutline16 />
          <span>
            {notice.text}
            {notice.action === 'apiKey' ? (
              <>
                {' '}
                <button
                  type="button"
                  className={styles.noticeAction}
                  onClick={() => openSettings('data')}
                >
                  {t('changeApiKey')}
                </button>
              </>
            ) : null}
          </span>
        </div>
      ) : null}
      {!streaming && !refused && view.searchResults.length > 0 ? (
        <div
          className={clsx(styles.summary, panelEntry === summaryEntry && styles.summaryActive)}
          onClick={() => toggleSearchPanel(summaryEntry, view.searchResults)}
        >
          <SiteThumbnails sources={view.searchResults} />
          <span>
            {t(
              view.searchResults.length === 1 ? 'messageSearchSummary' : 'messageSearchSummaries',
              { count: view.searchResults.length }
            )}
          </span>
        </div>
      ) : null}
      {streaming ? null : (
        <div className={styles.bottom}>
          <BranchSwitcher versions={versions} disabled={busy} onSelect={onSelectVersion} />
          <div className={clsx(styles.actions, isLast && styles.alwaysShow)}>
            {copyText ? <CopyButton text={copyText} /> : null}
            {responseText && !refused ? (
              <ReadAloudButton messageId={message.id} text={responseText} />
            ) : null}
            <IconButton
              icon={<IconRefreshOutline16 />}
              tooltip={t('regenerate')}
              tooltipPlacement="bottom"
              disabled={busy || refused}
              onClick={() => {
                stopReadAloud()
                regenerateReply(sessionId, message.id)
              }}
            />
            {moreOptions.length > 0 ? (
              <Menu options={moreOptions} maxHeight={280}>
                {({ toggle }) => (
                  <IconButton
                    icon={<IconEllipsisOutline16 />}
                    aria-label={t('more')}
                    onClick={toggle}
                  />
                )}
              </Menu>
            ) : null}
          </div>
          {message.bookmarked ? (
            <span className={styles.bookmarkedTag}>
              <IconBookmark width={11} height={11} />
              <span>{t('bookmarkedBadge')}</span>
            </span>
          ) : null}
          {message.usage || (!hideModelMeta && message.model) ? (
            <span className={styles.usage}>
              {!hideModelMeta && message.model ? (
                <span className={styles.modelMeta}>{message.model}</span>
              ) : null}
              {message.usage ? (
                <span>
                  {t('messageUsage', {
                    input: message.usage.input_tokens,
                    output: message.usage.output_tokens,
                  })}
                  {estimatedCost !== null ? ` · ${formatEstimatedCost(estimatedCost)}` : ''}
                </span>
              ) : null}
            </span>
          ) : null}
          {isLast && canContinueReply(message) ? (
            <Button
              variant="outlined"
              size="s"
              className={styles.continueButton}
              disabled={busy}
              onClick={() => {
                stopReadAloud()
                continueReply(sessionId, message.id)
              }}
            >
              {t('continueGenerating')}
            </Button>
          ) : null}
        </div>
      )}
      {modelPickerOpen ? (
        <Modal
          closable
          title={t('regenerateWithModel')}
          onClose={() => setModelPickerOpen(false)}
        >
          <div className={styles.modelPickerList}>
            {modelOptions.map((opt) => (
              <button
                key={`${opt.apiId}:${opt.model}`}
                type="button"
                className={styles.modelPickerItem}
                onClick={() => {
                  setModelPickerOpen(false)
                  stopReadAloud()
                  regenerateReply(sessionId, message.id, { apiId: opt.apiId, model: opt.model })
                }}
              >
                <span>{opt.model}</span>
                <span className={styles.modelPickerSub}>{opt.apiName}</span>
              </button>
            ))}
          </div>
        </Modal>
      ) : null}
      <ShareCardModal
        open={shareOpen}
        title={sessionTitle}
        question={questionText}
        answer={copyText ?? ''}
        model={message.model}
        onClose={() => setShareOpen(false)}
      />
    </div>
  )
})
