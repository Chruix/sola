import { streamChatMessage } from '../api/client.js'
import type { ApiConfig } from '../settings.js'
import { getReplyText } from './reply.js'
import type { AssistantMessage, UserMessage } from './types.js'

const COMPACT_SYSTEM_PROMPT =
  '你是对话记录浓缩助手。请把下面的历史对话浓缩成一段简洁、信息密度高的要点摘要，保留用户需求、关键决策、代码/文件名、数字约束与已给出的结论，不超过 280 字。'

/** 调用指定轻量模型浓缩早先对话轮次；用于预算超限自动摘要或 `/compact` 手动浓缩。 */
export const summarizeHistoryRounds = async (
  rounds: readonly [UserMessage, AssistantMessage][],
  config: ApiConfig,
  model: string,
  signal: AbortSignal,
  previousSummary?: string
): Promise<string> => {
  if (rounds.length === 0) {
    return previousSummary ?? ''
  }
  const transcript = rounds
    .map(([user, reply]) => {
      const answer = getReplyText(reply).trim()
      return `User: ${user.content.trim().slice(0, 600)}\nAssistant: ${answer.slice(0, 900)}`
    })
    .join('\n\n')
  const prompt = previousSummary
    ? `已有前情摘要：\n${previousSummary}\n\n新增需要合并浓缩的对话：\n${transcript}`
    : transcript
  let text = ''
  for await (const event of streamChatMessage(
    config.apiKey,
    {
      model,
      system: COMPACT_SYSTEM_PROMPT,
      messages: [{ role: 'user', content: prompt }],
      thinking: { type: 'disabled' },
      safety_check: { level: 'high' },
      max_tokens: 512,
    },
    signal,
    config
  )) {
    if (event.type === 'content_block_delta' && event.delta.type === 'text_delta') {
      text += event.delta.text
    }
  }
  return text.trim()
}

/** 用轻量辅助模型生成极简标题（非 DeepSeek 原生自动标题时的可选增强） */
export const generateShortTitle = async (
  question: string,
  config: ApiConfig,
  model: string,
  signal: AbortSignal
): Promise<string> => {
  const prompt = question.trim().slice(0, 300)
  if (!prompt) {
    return ''
  }
  let text = ''
  for await (const event of streamChatMessage(
    config.apiKey,
    {
      model,
      system: '请用不超过 12 个字或 6 个英文单词概括用户问题的主题作为对话标题，不要引号或标点。',
      messages: [{ role: 'user', content: prompt }],
      thinking: { type: 'disabled' },
      safety_check: { level: 'high' },
      max_tokens: 32,
    },
    signal,
    config
  )) {
    if (event.type === 'content_block_delta' && event.delta.type === 'text_delta') {
      text += event.delta.text
    }
  }
  return text.replace(/[\r\n"“”'‘’。.,!！?？]+$/g, '').trim().slice(0, 40)
}
