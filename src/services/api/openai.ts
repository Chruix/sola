/**
 * OpenAI Chat Completions 兼容协议的流式适配器。
 *
 * 对外只产出本应用内部的 MessageStreamEvent（与 DeepSeek 的 Anthropic 兼容事件同构），
 * 这样下层回复归并、思考块、用量统计等逻辑全部复用，无需为每种协议复制一份。
 *
 * 兼容要点：
 * - 文本增量在 choices[0].delta.content；思考增量兼容 reasoning_content（DeepSeek）与 reasoning（OpenRouter）。
 * - finish_reason 映射到本应用的 StopReason：stop→end_turn、length→max_tokens、content_filter→refusal。
 * - usage 在带 stream_options.include_usage 的最后一个 chunk 里（不带时为 undefined）。
 * - 只发送标准字段：不发送 DeepSeek 的 thinking / safety_check / tools / title 等扩展。
 */

import { ApiError, request } from './http.js'
import { openAiApiBase } from './protocols.js'
import { readServerSentEvents } from './sse.js'
import type { CreateMessageRequest, MessageStreamEvent, MessageUsage, StopReason } from './types.js'

const isRecord = (value: unknown): value is Record<string, unknown> =>
  value !== null && typeof value === 'object' && !Array.isArray(value)

/** 内部消息 → OpenAI Chat Completions messages；跳过 DeepSeek 专属的 latest_reminder 角色。 */
type OpenAIContentPart = { type: 'text'; text: string } | { type: 'image_url'; image_url: { url: string } }
type OpenAIMessage = { role: 'system' | 'user' | 'assistant'; content: string | OpenAIContentPart[] }

const textOfBlocks = (blocks: unknown[]): string =>
  blocks
    .map((block) => (isRecord(block) && block.type === 'text' && typeof block.text === 'string' ? block.text : ''))
    .join('')

/** 用户 content：纯文本时仍是字符串（兼容所有兼容服务），有 inline 图片时改多段 image_url。 */
const toOpenAIUserContent = (content: unknown): string | OpenAIContentPart[] | null => {
  if (typeof content === 'string') {return content || null}
  if (!Array.isArray(content)) {return null}
  const parts: OpenAIContentPart[] = []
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
      parts.push({ type: 'image_url', image_url: { url: `data:${block.source.media_type};base64,${block.source.data}` } })
    }
  }
  if (parts.length === 0) {return null}
  if (parts.every((part) => part.type === 'text')) {return (parts as { type: 'text'; text: string }[]).map((part) => part.text).join('')}
  return parts
}

export const toOpenAIMessages = (body: CreateMessageRequest): OpenAIMessage[] => {
  const messages: OpenAIMessage[] = []
  if (body.system.trim()) {
    messages.push({ role: 'system', content: body.system })
  }
  for (const message of body.messages) {
    if (message.role === 'latest_reminder') {
      continue
    }
    if (message.role === 'user') {
      const content = toOpenAIUserContent(message.content)
      if (content) {
        messages.push({ role: 'user', content })
      }
      continue
    }
    const content = textOfBlocks(
      Array.isArray(message.content) ? (message.content as unknown[]) : []
    )
    if (content) {
      messages.push({ role: 'assistant', content })
    }
  }
  return messages
}

const mapStopReason = (reason: unknown): StopReason => {
  switch (reason) {
    case 'length':
      return 'max_tokens'
    case 'content_filter':
      return 'refusal'
    case 'tool_calls':
    case 'function_call':
      return 'tool_use'
    default:
      return 'end_turn'
  }
}

const numberOrZero = (value: unknown): number =>
  typeof value === 'number' && Number.isFinite(value) ? value : 0

/** OpenAI usage → 内部 MessageUsage（缺失字段补 0，所有字段都是有限数字）。 */
export const mapOpenAIUsage = (raw: Record<string, unknown>): MessageUsage => {
  const promptDetails = isRecord(raw.prompt_tokens_details) ? raw.prompt_tokens_details : {}
  return {
    input_tokens: numberOrZero(raw.prompt_tokens),
    cache_creation_input_tokens: numberOrZero(promptDetails.cache_creation_input_tokens),
    cache_read_input_tokens: numberOrZero(promptDetails.cached_tokens),
    output_tokens: numberOrZero(raw.completion_tokens),
  }
}

/** 非流式 JSON 错误体（部分兼容服务 200 返回 error）与流式 error 帧共用判断。 */
const readStreamError = (payload: unknown): string | null => {
  if (isRecord(payload) && isRecord(payload.error)) {
    const message = payload.error.message
    return typeof message === 'string' ? message : JSON.stringify(payload.error)
  }
  return null
}

export async function* streamOpenAIMessage(
  apiKey: string,
  body: CreateMessageRequest,
  signal: AbortSignal,
  origin: string
): AsyncGenerator<MessageStreamEvent> {
  const payload = {
    model: body.model,
    messages: toOpenAIMessages(body),
    stream: true,
    stream_options: { include_usage: true },
    ...(body.thinking?.type === 'enabled'
      ? { reasoning_effort: body.reasoning_effort ?? 'medium' }
      : {}),
    ...(typeof body.temperature === 'number' ? { temperature: body.temperature } : {}),
    ...(typeof body.max_tokens === 'number' ? { max_tokens: body.max_tokens } : {}),
  }
  const response = await request(`${openAiApiBase(origin)}/chat/completions`, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      Accept: 'text/event-stream',
      ...(apiKey ? { Authorization: `Bearer ${apiKey}` } : {}),
    },
    body: JSON.stringify(payload),
    signal,
  })
  const contentType = response.headers.get('Content-Type') ?? ''
  if (!response.body || !contentType.includes('text/event-stream')) {
    throw await readProtocolError(response)
  }

  let started = false
  let blockIndex = -1
  let current: 'text' | 'thinking' | null = null
  let finishReason: unknown = undefined
  let usage: MessageUsage | undefined

  const startBlock = (kind: 'text' | 'thinking'): MessageStreamEvent => {
    blockIndex += 1
    current = kind
    return {
      type: 'content_block_start',
      index: blockIndex,
      content_block: kind === 'text' ? { type: 'text', text: '' } : { type: 'thinking', thinking: '', signature: '' },
    }
  }

  for await (const { data } of readServerSentEvents(response.body, signal)) {
    if (!data.trim()) {
      continue
    }
    if (data.trim() === '[DONE]') {
      break
    }
    let parsed: unknown
    try {
      parsed = JSON.parse(data)
    } catch {
      continue
    }
    const error = readStreamError(parsed)
    if (error !== null) {
      throw new ApiError('stream', error)
    }
    if (!isRecord(parsed)) {
      continue
    }
    if (!started) {
      started = true
      yield {
        type: 'message_start',
        message: {
          id: typeof parsed.id === 'string' && parsed.id ? parsed.id : `openai-${Date.now()}`,
          model: typeof parsed.model === 'string' && parsed.model ? parsed.model : body.model,
        },
      }
    }
    const choices = Array.isArray(parsed.choices) ? parsed.choices : []
    const choice = choices.length > 0 && isRecord(choices[0]) ? choices[0] : null
    if (choice) {
      const delta = isRecord(choice.delta) ? choice.delta : {}
      const reasoning =
        typeof delta.reasoning_content === 'string'
          ? delta.reasoning_content
          : typeof delta.reasoning === 'string'
            ? delta.reasoning
            : ''
      if (reasoning) {
        if (current !== 'thinking') {
          if (current !== null) {
            yield { type: 'content_block_stop', index: blockIndex }
          }
          yield startBlock('thinking')
        }
        yield { type: 'content_block_delta', index: blockIndex, delta: { type: 'thinking_delta', thinking: reasoning } }
      }
      const content = typeof delta.content === 'string' ? delta.content : ''
      if (content) {
        if (current !== 'text') {
          if (current !== null) {
            yield { type: 'content_block_stop', index: blockIndex }
          }
          yield startBlock('text')
        }
        yield { type: 'content_block_delta', index: blockIndex, delta: { type: 'text_delta', text: content } }
      }
      if (choice.finish_reason !== undefined && choice.finish_reason !== null) {
        finishReason = choice.finish_reason
      }
    }
    if (isRecord(parsed.usage)) {
      usage = mapOpenAIUsage(parsed.usage)
    }
  }

  if (!started) {
    throw new ApiError('protocol', '')
  }
  if (current !== null) {
    yield { type: 'content_block_stop', index: blockIndex }
  }
  yield {
    type: 'message_delta',
    delta: { stop_reason: mapStopReason(finishReason), stop_sequence: null },
    ...(usage ? { usage } : {}),
  }
  yield { type: 'message_stop' }
}

/** 兼容服务在 200 却不是 SSE 时，把响应体作为错误信息抛出。 */
const readProtocolError = async (response: Response): Promise<ApiError> => {
  const text = await response.text().catch(() => '')
  try {
    const body: unknown = JSON.parse(text)
    const error = readStreamError(body)
    if (error !== null) {
      return new ApiError('protocol', error)
    }
  } catch {
    // 非 JSON，直接下文用原文
  }
  return new ApiError('protocol', text)
}