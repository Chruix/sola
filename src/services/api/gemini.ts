/**
 * Google Gemini 原生协议（Generative Language API v1beta）流式适配器。
 * - POST {base}/models/{model}:streamGenerateContent?alt=sse
 * - x-goog-api-key 鉴权
 * - parts[].thought=true → thinking_delta；普通 text → text_delta
 * - usageMetadata → MessageUsage；finishReason → StopReason
 */
import { ApiError, request } from './http.js'
import { googleApiBase } from './protocols.js'
import { readServerSentEvents } from './sse.js'
import type { CreateMessageRequest, MessageStreamEvent, MessageUsage, StopReason } from './types.js'

const isRecord = (value: unknown): value is Record<string, unknown> =>
  value !== null && typeof value === 'object' && !Array.isArray(value)

const number = (value: unknown): number => (typeof value === 'number' && Number.isFinite(value) ? value : 0)

/** 内部 MessageParam → Gemini contents（role: user/model，空消息跳过，同角色合并）。 */
export type GeminiPart = { text: string } | { inlineData: { mimeType: string; data: string } }

export const toGeminiContents = (body: CreateMessageRequest) => {
  const contents: { role: 'user' | 'model'; parts: GeminiPart[] }[] = []
  for (const message of body.messages) {
    if (message.role === 'latest_reminder') {
      continue
    }
    const parts: GeminiPart[] = []
    if (typeof message.content === 'string') {
      if (message.content) {parts.push({ text: message.content })}
    } else {
      for (const block of message.content) {
        if (block.type === 'text' && block.text) {parts.push({ text: block.text })}
        else if (block.type === 'image' && block.source.type === 'base64') {
          parts.push({ inlineData: { mimeType: block.source.media_type, data: block.source.data } })
        }
      }
    }
    if (parts.length === 0) {continue}
    const role = message.role === 'assistant' ? 'model' : 'user'
    const last = contents.at(-1)
    if (last && last.role === role) {last.parts.push(...parts)}
    else {contents.push({ role, parts })}
  }
  return contents
}

const GEMINI_THINKING_BUDGET = {
  low: 1024,
  medium: 4096,
  high: 8192,
} as const

export const toGeminiPayload = (body: CreateMessageRequest) => {
  const generationConfig: Record<string, unknown> = {}
  if (body.thinking?.type === 'enabled') {
    generationConfig.thinkingConfig = {
      includeThoughts: true,
      thinkingBudget: GEMINI_THINKING_BUDGET[body.reasoning_effort ?? 'medium'],
    }
  }
  if (typeof body.temperature === 'number') {generationConfig.temperature = body.temperature}
  if (typeof body.max_tokens === 'number') {generationConfig.maxOutputTokens = body.max_tokens}
  return {
    ...(body.system.trim() ? { systemInstruction: { parts: [{ text: body.system }] } } : {}),
    contents: toGeminiContents(body),
    ...(Object.keys(generationConfig).length ? { generationConfig } : {}),
  }
}

const mapStopReason = (reason: unknown): StopReason => {
  switch (reason) {
    case 'MAX_TOKENS':
      return 'max_tokens'
    case 'SAFETY':
    case 'RECITATION':
    case 'BLOCKLIST':
    case 'PROHIBITED_CONTENT':
    case 'SPII':
      return 'refusal'
    default:
      return 'end_turn'
  }
}

export const mapGeminiUsage = (raw: Record<string, unknown>): MessageUsage => ({
  input_tokens: number(raw.promptTokenCount),
  cache_creation_input_tokens: 0,
  cache_read_input_tokens: number(raw.cachedContentTokenCount),
  output_tokens: number(raw.candidatesTokenCount) + number(raw.thoughtsTokenCount),
})

export async function* streamGeminiMessage(
  apiKey: string,
  body: CreateMessageRequest,
  signal: AbortSignal,
  origin: string
): AsyncGenerator<MessageStreamEvent> {
  const model = body.model.replace(/^models\//, '')
  const url = `${googleApiBase(origin)}/models/${encodeURIComponent(model)}:streamGenerateContent?alt=sse`
  const response = await request(url, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      Accept: 'text/event-stream',
      'x-goog-api-key': apiKey,
    },
    body: JSON.stringify(toGeminiPayload(body)),
    signal,
  })
  const contentType = response.headers.get('Content-Type') ?? ''
  if (!response.body || !contentType.includes('text/event-stream')) {
    const text = await response.text().catch(() => '')
    throw new ApiError('protocol', text)
  }

  let started = false
  let blockIndex = -1
  let current: 'text' | 'thinking' | null = null
  let finishReason: unknown
  let usage: MessageUsage | undefined

  for await (const { data } of readServerSentEvents(response.body, signal)) {
    if (!data.trim()) {
      continue
    }
    let parsed: unknown
    try {
      parsed = JSON.parse(data)
    } catch {
      continue
    }
    if (isRecord(parsed) && isRecord(parsed.error)) {
      throw new ApiError('stream', typeof parsed.error.message === 'string' ? parsed.error.message : data)
    }
    if (!isRecord(parsed)) {
      continue
    }
    if (!started) {
      started = true
      yield {
        type: 'message_start',
        message: { id: `gemini-${Date.now()}`, model },
      }
    }
    const candidates = Array.isArray(parsed.candidates) ? parsed.candidates : []
    const candidate = candidates.find(isRecord)
    if (candidate && isRecord(candidate.content) && Array.isArray(candidate.content.parts)) {
      for (const part of candidate.content.parts) {
        if (!isRecord(part) || typeof part.text !== 'string') {
          continue
        }
        const kind: 'text' | 'thinking' = part.thought === true ? 'thinking' : 'text'
        if (current !== kind) {
          if (current !== null) {
            yield { type: 'content_block_stop', index: blockIndex }
          }
          blockIndex += 1
          current = kind
          yield {
            type: 'content_block_start',
            index: blockIndex,
            content_block:
              kind === 'text'
                ? { type: 'text', text: '' }
                : { type: 'thinking', thinking: '', signature: '' },
          }
        }
        yield {
          type: 'content_block_delta',
          index: blockIndex,
          delta:
            kind === 'text'
              ? { type: 'text_delta', text: part.text }
              : { type: 'thinking_delta', thinking: part.text },
        }
      }
    }
    if (candidate && candidate.finishReason) {
      finishReason = candidate.finishReason
    }
    if (isRecord(parsed.usageMetadata)) {
      usage = mapGeminiUsage(parsed.usageMetadata)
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