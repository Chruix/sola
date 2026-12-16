/**
 * Anthropic 官方 Messages API 的流式适配器。
 * Anthropic 的 SSE 事件结构与本应用内部的 MessageStreamEvent 基本同构（内部类型就取自它），
 * 这里只做请求体清洗（去掉 DeepSeek 专属字段）与用量字段归一。
 */

import { ApiError, request } from './http.js'
import { anthropicApiBase } from './protocols.js'
import { readServerSentEvents } from './sse.js'
import type { CreateMessageRequest, MessageStreamEvent, MessageUsage } from './types.js'

const isRecord = (value: unknown): value is Record<string, unknown> =>
  value !== null && typeof value === 'object' && !Array.isArray(value)

const number = (value: unknown): number => (typeof value === 'number' && Number.isFinite(value) ? value : 0)

const normalizeUsage = (value: unknown): MessageUsage | undefined =>
  isRecord(value)
    ? {
        input_tokens: number(value.input_tokens),
        cache_creation_input_tokens: number(value.cache_creation_input_tokens),
        cache_read_input_tokens: number(value.cache_read_input_tokens),
        output_tokens: number(value.output_tokens),
      }
    : undefined

type AnthropicContentPart = { type: 'text'; text: string } | { type: 'image'; source: { type: 'base64'; media_type: string; data: string } }

const toAnthropicContent = (content: unknown): string | AnthropicContentPart[] => {
  if (typeof content === 'string') {return content}
  if (!Array.isArray(content)) {return ''}
  const parts: AnthropicContentPart[] = []
  for (const block of content) {
    if (!isRecord(block)) {continue}
    if (block.type === 'text' && typeof block.text === 'string') {
      if (block.text) {parts.push({ type: 'text', text: block.text })}
    } else if (
      block.type === 'image' &&
      isRecord(block.source) &&
      block.source.type === 'base64' &&
      typeof block.source.media_type === 'string' &&
      typeof block.source.data === 'string'
    ) {
      parts.push({ type: 'image', source: { type: 'base64', media_type: block.source.media_type, data: block.source.data } })
    }
  }
  if (parts.every((part) => part.type === 'text')) {
    return (parts as { type: 'text'; text: string }[]).map((part) => part.text).join('')
  }
  return parts
}

/** 内部消息 → Anthropic Messages API 的标准 messages（不带 latest_reminder 等扩展角色）。 */
export const toAnthropicMessages = (body: CreateMessageRequest) => {
  const messages: { role: 'user' | 'assistant'; content: string | AnthropicContentPart[] }[] = []
  for (const message of body.messages) {
    if (message.role === 'latest_reminder') {
      continue
    }
    const content = toAnthropicContent(message.content)
    if (content) {
      messages.push({ role: message.role, content })
    }
  }
  return messages
}

const EFFORT_BUDGET_TOKENS = {
  low: 1024,
  medium: 4096,
  high: 10240,
} as const

export async function* streamAnthropicMessage(
  apiKey: string,
  body: CreateMessageRequest,
  signal: AbortSignal,
  origin: string
): AsyncGenerator<MessageStreamEvent> {
  const thinkingEnabled = body.thinking?.type === 'enabled'
  const budgetTokens = EFFORT_BUDGET_TOKENS[body.reasoning_effort ?? 'medium']
  const maxTokens = thinkingEnabled
    ? Math.max(body.max_tokens ?? 8192, budgetTokens + 2048)
    : (body.max_tokens ?? 8192)
  const response = await request(`${anthropicApiBase(origin)}/messages`, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      Accept: 'text/event-stream',
      'x-api-key': apiKey,
      'anthropic-version': '2023-06-01',
      // Anthropic 浏览器直连需要显式声明（官方 SDK 的 danger flag）
      'anthropic-dangerous-direct-browser-access': 'true',
    },
    body: JSON.stringify({
      model: body.model,
      max_tokens: maxTokens,
      ...(typeof body.temperature === 'number' ? { temperature: body.temperature } : {}),
      ...(body.system.trim() ? { system: body.system } : {}),
      messages: toAnthropicMessages(body),
      stream: true,
      ...(thinkingEnabled ? { thinking: { type: 'enabled', budget_tokens: budgetTokens } } : {}),
    }),
    signal,
  })
  const contentType = response.headers.get('Content-Type') ?? ''
  if (!response.body || !contentType.includes('text/event-stream')) {
    const text = await response.text().catch(() => '')
    throw new ApiError('protocol', text)
  }

  for await (const { event, data } of readServerSentEvents(response.body, signal)) {
    let payload: unknown
    try {
      payload = JSON.parse(data)
    } catch {
      continue
    }
    if (!isRecord(payload)) {
      continue
    }
    if (event === 'error' || payload.type === 'error') {
      const error = payload.error
      throw new ApiError('stream', isRecord(error) && typeof error.message === 'string' ? error.message : data)
    }
    const type = payload.type
    if (type === 'message_start' && isRecord(payload.message)) {
      yield {
        ...payload,
        type: 'message_start',
        message: {
          ...payload.message,
          id: typeof payload.message.id === 'string' ? payload.message.id : '',
          model: typeof payload.message.model === 'string' ? payload.message.model : body.model,
          usage: normalizeUsage(payload.message.usage),
        },
      } as MessageStreamEvent
      continue
    }
    if (type === 'message_delta') {
      const delta = isRecord(payload.delta) ? payload.delta : {}
      const reason = typeof delta.stop_reason === 'string' ? delta.stop_reason : 'end_turn'
      const stopReason =
        reason === 'max_tokens' ? 'max_tokens' : reason === 'tool_use' ? 'tool_use' : reason === 'refusal' ? 'refusal' : 'end_turn'
      yield {
        type: 'message_delta',
        delta: { stop_reason: stopReason, stop_sequence: null },
        usage: normalizeUsage(payload.usage),
      }
      continue
    }
    if (type === 'content_block_start' || type === 'content_block_delta' || type === 'content_block_stop' || type === 'message_stop' || type === 'ping') {
      yield payload as unknown as MessageStreamEvent
    }
  }
}