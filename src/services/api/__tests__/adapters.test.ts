import assert from 'node:assert/strict'
import test from 'node:test'

;(globalThis as typeof globalThis & { __API_ORIGIN__?: string }).__API_ORIGIN__ = 'https://api.deepseek.com'
const { apiModelsUrl, getProtocolCapabilities, openAiApiBase, anthropicApiBase } = await import('../protocols.js')
const { mapOpenAIUsage, streamOpenAIMessage, toOpenAIMessages } = await import('../openai.js')
const { streamAnthropicMessage, toAnthropicMessages } = await import('../anthropic.js')
import type { CreateMessageRequest, MessageStreamEvent } from '../types.js'

const body = (overrides: Partial<CreateMessageRequest> = {}): CreateMessageRequest => ({
  model: 'test-model',
  system: 'system prompt',
  messages: [
    { role: 'latest_reminder', content: '2026-01-01, Web' },
    { role: 'user', content: '你好' },
    { role: 'assistant', content: [{ type: 'text', text: '你好！' }] },
    { role: 'user', content: '继续' },
  ],
  thinking: { type: 'disabled' },
  tools: [],
  safety_check: { level: 'high' },
  ...overrides,
})

const sse = (lines: string[]): Response =>
  new Response(
    new ReadableStream({
      start(controller) {
        controller.enqueue(new TextEncoder().encode(lines.join('\n\n') + '\n\n'))
        controller.close()
      },
    }),
    { status: 200, headers: { 'Content-Type': 'text/event-stream' } }
  )

const collect = async (gen: AsyncGenerator<MessageStreamEvent>) => {
  const events: MessageStreamEvent[] = []
  for await (const event of gen) {
    events.push(event)
  }
  return events
}

test('protocol endpoints handle /v1 base URLs', () => {
  assert.equal(openAiApiBase('https://api.openai.com'), 'https://api.openai.com/v1')
  assert.equal(openAiApiBase('https://api.openai.com/v1/'), 'https://api.openai.com/v1')
  assert.equal(anthropicApiBase('https://api.anthropic.com'), 'https://api.anthropic.com/v1')
  assert.equal(apiModelsUrl('deepseek', 'https://api.deepseek.com'), 'https://api.deepseek.com/models')
  assert.equal(apiModelsUrl('openai', 'http://localhost:11434/v1'), 'http://localhost:11434/v1/models')
  assert.equal(apiModelsUrl('anthropic', 'https://api.anthropic.com'), 'https://api.anthropic.com/v1/models')
  assert.equal(getProtocolCapabilities('deepseek').search, true)
  assert.equal(getProtocolCapabilities('openai').search, false)
  assert.equal(getProtocolCapabilities('openai').files, false)
})

test('toOpenAIMessages skips latest_reminder and joins text blocks', () => {
  const messages = toOpenAIMessages(body())
  assert.deepEqual(messages, [
    { role: 'system', content: 'system prompt' },
    { role: 'user', content: '你好' },
    { role: 'assistant', content: '你好！' },
    { role: 'user', content: '继续' },
  ])
  assert.equal(toOpenAIMessages(body({ system: '  ' }))[0].role, 'user')
})

test('mapOpenAIUsage converts prompt/completion token fields', () => {
  assert.deepEqual(
    mapOpenAIUsage({
      prompt_tokens: 12,
      completion_tokens: 5,
      prompt_tokens_details: { cached_tokens: 3 },
    }),
    {
      input_tokens: 12,
      cache_creation_input_tokens: 0,
      cache_read_input_tokens: 3,
      output_tokens: 5,
    }
  )
})

test('streamOpenAIMessage maps reasoning, text and usage to MessageStreamEvent', async () => {
  const originalFetch = globalThis.fetch
  let captured: RequestInit | undefined
  globalThis.fetch = (async (_url: string | URL | Request, init?: RequestInit) => {
    captured = init
    return sse([
      'data: {"id":"chatcmpl-1","model":"gpt-test","choices":[{"index":0,"delta":{"role":"assistant","reasoning_content":"先想"}}]}',
      'data: {"id":"chatcmpl-1","choices":[{"index":0,"delta":{"reasoning_content":"一下"}}]}',
      'data: {"id":"chatcmpl-1","choices":[{"index":0,"delta":{"content":"你好"}}]}',
      'data: {"id":"chatcmpl-1","choices":[{"index":0,"delta":{"content":"！"}}]}',
      'data: {"id":"chatcmpl-1","choices":[{"index":0,"delta":{},"finish_reason":"stop"}],"usage":{"prompt_tokens":10,"completion_tokens":4,"prompt_tokens_details":{"cached_tokens":2}}}',
      'data: [DONE]',
    ])
  }) as typeof fetch
  try {
    const events = await collect(streamOpenAIMessage('sk-test', body(), new AbortController().signal, 'https://api.example.com/v1'))
    assert.equal(events[0].type, 'message_start')
    const text = events
      .filter((e) => e.type === 'content_block_delta' && e.delta.type === 'text_delta')
      .map((e) => (e.type === 'content_block_delta' && e.delta.type === 'text_delta' ? e.delta.text : ''))
      .join('')
    const thinking = events
      .filter((e) => e.type === 'content_block_delta' && e.delta.type === 'thinking_delta')
      .map((e) => (e.type === 'content_block_delta' && e.delta.type === 'thinking_delta' ? e.delta.thinking : ''))
      .join('')
    assert.equal(text, '你好！')
    assert.equal(thinking, '先想一下')
    const delta = events.find((e) => e.type === 'message_delta')
    assert.deepEqual(delta && delta.type === 'message_delta' ? delta.delta.stop_reason : null, 'end_turn')
    assert.deepEqual(delta && delta.type === 'message_delta' ? delta.usage : null, {
      input_tokens: 10,
      cache_creation_input_tokens: 0,
      cache_read_input_tokens: 2,
      output_tokens: 4,
    })
    assert.equal(events.at(-1)?.type, 'message_stop')
    const sent = JSON.parse(String(captured?.body)) as Record<string, unknown>
    assert.equal(sent.model, 'test-model')
    assert.equal(sent.stream, true)
    assert.equal('thinking' in sent, false)
    assert.equal('safety_check' in sent, false)
  } finally {
    globalThis.fetch = originalFetch
  }
})

test('streamOpenAIMessage maps length to max_tokens and rejects error frames', async () => {
  const originalFetch = globalThis.fetch
  globalThis.fetch = (async () =>
    sse([
      'data: {"id":"x","choices":[{"index":0,"delta":{"content":"hi"},"finish_reason":"length"}]}',
      'data: [DONE]',
    ])) as typeof fetch
  try {
    const events = await collect(streamOpenAIMessage('sk', body(), new AbortController().signal, 'https://x'))
    const delta = events.find((e) => e.type === 'message_delta')
    assert.equal(delta && delta.type === 'message_delta' ? delta.delta.stop_reason : '', 'max_tokens')
  } finally {
    globalThis.fetch = originalFetch
  }
  globalThis.fetch = (async () => sse(['data: {"error":{"message":"bad key"}}'])) as typeof fetch
  try {
    await assert.rejects(async () => {
      await collect(streamOpenAIMessage('sk', body(), new AbortController().signal, 'https://x'))
    }, /bad key/)
  } finally {
    globalThis.fetch = originalFetch
  }
})

test('streamAnthropicMessage sends standard fields and forwards SSE events', async () => {
  const originalFetch = globalThis.fetch
  let captured: RequestInit | undefined
  let capturedUrl = ''
  globalThis.fetch = (async (url: string | URL | Request, init?: RequestInit) => {
    captured = init
    capturedUrl = String(url)
    return sse([
      'event: message_start\ndata: {"type":"message_start","message":{"id":"msg_1","model":"claude-test","usage":{"input_tokens":3,"output_tokens":0}}}',
      'event: content_block_start\ndata: {"type":"content_block_start","index":0,"content_block":{"type":"text","text":""}}',
      'event: content_block_delta\ndata: {"type":"content_block_delta","index":0,"delta":{"type":"text_delta","text":"你好"}}',
      'event: content_block_stop\ndata: {"type":"content_block_stop","index":0}',
      'event: message_delta\ndata: {"type":"message_delta","delta":{"stop_reason":"end_turn"},"usage":{"output_tokens":2}}',
      'event: message_stop\ndata: {"type":"message_stop"}',
    ])
  }) as typeof fetch
  try {
    const events = await collect(streamAnthropicMessage('sk-ant', body(), new AbortController().signal, 'https://api.anthropic.com'))
    assert.ok(capturedUrl.endsWith('/v1/messages'))
    const sent = JSON.parse(String(captured?.body)) as Record<string, unknown>
    assert.equal(sent.max_tokens, 8192)
    assert.equal('thinking' in sent, false)
    assert.equal('safety_check' in sent, false)
    assert.ok(captured)
    assert.equal((captured.headers as Record<string, string>)['anthropic-version'], '2023-06-01')
    assert.ok(events.some((e) => e.type === 'content_block_delta'))
    assert.equal(events.at(-1)?.type, 'message_stop')
  } finally {
    globalThis.fetch = originalFetch
  }
  assert.equal(toAnthropicMessages(body()).length, 3)
})