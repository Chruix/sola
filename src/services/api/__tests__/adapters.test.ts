import assert from 'node:assert/strict'
import test from 'node:test'

;(globalThis as typeof globalThis & { __API_ORIGIN__?: string }).__API_ORIGIN__ = 'https://api.deepseek.com'
const { apiModelsUrl, getProtocolCapabilities, openAiApiBase, anthropicApiBase } = await import('../protocols.js')
const { mapOpenAIUsage, streamOpenAIMessage, toOpenAIMessages } = await import('../openai.js')
const { streamAnthropicMessage, toAnthropicMessages } = await import('../anthropic.js')
const { mapGeminiUsage, streamGeminiMessage, toGeminiContents } = await import('../gemini.js')
const { getModelCapabilities, resolveRequestCapabilities } = await import('../modelCapabilities.js')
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
  assert.equal(getProtocolCapabilities('openai').vision, true)
  assert.equal(apiModelsUrl('google', 'https://generativelanguage.googleapis.com'), 'https://generativelanguage.googleapis.com/v1beta/models')
  assert.equal(getProtocolCapabilities('google').thinking, true)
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

test('Gemini native: contents mapping and streaming thinking/text/usage', async () => {
  const contents = toGeminiContents(body())
  assert.deepEqual(contents.map((c) => c.role), ['user', 'model', 'user'])
  assert.equal((contents[0].parts[0] as { text?: string }).text, '你好')

  const originalFetch = globalThis.fetch
  let captured: RequestInit | undefined
  let capturedUrl = ''
  globalThis.fetch = (async (url: string | URL | Request, init?: RequestInit) => {
    captured = init
    capturedUrl = String(url)
    return sse([
      'data: {"candidates":[{"content":{"parts":[{"text":"先想想","thought":true}]}}]}',
      'data: {"candidates":[{"content":{"parts":[{"text":"你好 Gemini"}]},"finishReason":"STOP"}],"usageMetadata":{"promptTokenCount":8,"candidatesTokenCount":5,"thoughtsTokenCount":2}}',
    ])
  }) as typeof fetch
  try {
    const events = await collect(streamGeminiMessage('gk-test', body(), new AbortController().signal, 'https://generativelanguage.googleapis.com'))
    assert.ok(captured)
    assert.ok(capturedUrl.includes('/v1beta/models/test-model:streamGenerateContent?alt=sse'))
    assert.equal((captured.headers as Record<string, string>)['x-goog-api-key'], 'gk-test')
    const text = events
      .filter((e) => e.type === 'content_block_delta' && e.delta.type === 'text_delta')
      .map((e) => (e.type === 'content_block_delta' && e.delta.type === 'text_delta' ? e.delta.text : ''))
      .join('')
    assert.equal(text, '你好 Gemini')
    const delta = events.find((e) => e.type === 'message_delta')
    assert.deepEqual(delta && delta.type === 'message_delta' ? delta.usage : null, mapGeminiUsage({ promptTokenCount: 8, candidatesTokenCount: 5, thoughtsTokenCount: 2 }))
    assert.equal(events.at(-1)?.type, 'message_stop')
    const sent = JSON.parse(String(captured?.body)) as Record<string, unknown>
    assert.ok(isObject(sent.systemInstruction))
    assert.equal('safety_check' in sent, false)
  } finally {
    globalThis.fetch = originalFetch
  }
})

function isObject(v: unknown): v is Record<string, unknown> { return typeof v === 'object' && v !== null }
test('model capability inference: reasoning/vision model names enable UI capabilities', () => {
  assert.equal(getModelCapabilities('openai', 'gpt-4o-mini').vision, true)
  assert.equal(getModelCapabilities('openai', 'o3-mini').thinking, true)
  assert.equal(getModelCapabilities('openai', 'some-unknown-model').thinking, false)
  assert.equal(getModelCapabilities('anthropic', 'claude-3-7-sonnet').thinking, true)
  assert.equal(getModelCapabilities('deepseek', 'deepseek-v4-pro').search, false)
  assert.equal(getModelCapabilities('deepseek', 'deepseek-v4-pro').autoTitle, false)
  assert.equal(getModelCapabilities('deepseek', 'deepseek-flash').search, true)
})
test('request capability gating drops unsupported thinking and allows custom search', () => {
  assert.deepEqual(
    resolveRequestCapabilities('openai', 'mock-gpt', { thinking: true, search: false }),
    { thinking: false, search: false }
  )
  assert.deepEqual(
    resolveRequestCapabilities('openai', 'mock-gpt', { thinking: false, search: true }, 'custom'),
    { thinking: false, search: true }
  )
  assert.deepEqual(
    resolveRequestCapabilities('openai', 'o3-mini', { thinking: true, search: false }),
    { thinking: true, search: false }
  )
})
test('inline base64 image blocks map to OpenAI image_url and Gemini inlineData', () => {
  const withImage = body({ messages: [{ role: 'user', content: [{ type: 'text', text: '看图' }, { type: 'image', source: { type: 'base64', media_type: 'image/png', data: 'AAAA' } }] }] })
  const openai = toOpenAIMessages(withImage)
  const last = openai.at(-1)
  assert.ok(Array.isArray(last?.content))
  assert.deepEqual(last?.content, [
    { type: 'text', text: '看图' },
    { type: 'image_url', image_url: { url: 'data:image/png;base64,AAAA' } },
  ])
  const gm = toGeminiContents(withImage)
  assert.deepEqual(gm[0].parts, [{ text: '看图' }, { inlineData: { mimeType: 'image/png', data: 'AAAA' } }])
})
test('local document text: markdown/txt parsing and parseable file detection', async () => {
  const { isLocallyParseableFile, readLocalDocumentText } = await import('../../files/localDocumentText.js')
  assert.equal(isLocallyParseableFile({ name: 'notes.md' }), true)
  assert.equal(isLocallyParseableFile({ name: 'a.docx' }), true)
  assert.equal(isLocallyParseableFile({ name: 'a.zip' }), false)
  const txt = await readLocalDocumentText(new File(['# 标题\n\n正文'], 'notes.md', { type: 'text/markdown' }))
  assert.equal(txt, '# 标题\n\n正文')
})
test('Anthropic messages map inline base64 image blocks', () => {
  const withImage = body({ messages: [{ role: 'user', content: [{ type: 'text', text: '看图' }, { type: 'image', source: { type: 'base64', media_type: 'image/png', data: 'AAAA' } }] }] })
  const ms = toAnthropicMessages(withImage)
  assert.deepEqual(ms[0].content, [
    { type: 'text', text: '看图' },
    { type: 'image', source: { type: 'base64', media_type: 'image/png', data: 'AAAA' } },
  ])
})
test('voice service adapter: independent ASR/TTS provider selection via OpenAI-compatible settings', async () => {
  const settings = await import('../../settings.js')
  const { transcribeAudio, synthesizeAudio } = await import('../../voice/service.js')
  const original = globalThis.fetch
  const urls: string[] = []
  globalThis.fetch = (async (url: string | URL | Request) => {
    urls.push(String(url))
    if (String(url).includes('/audio/transcriptions')) {return new Response(JSON.stringify({ text: 'hello asr' }))}
    return new Response(new Uint8Array([1, 2, 3]).buffer)
  }) as typeof fetch
  try {
    settings.setVoiceService({ asr: 'openai-compatible', tts: 'openai-compatible', origin: 'https://voice.example/v1', apiKey: 'sk-v', asrModel: 'whisper-1', ttsModel: 'tts-1', ttsVoice: 'alloy' })
    assert.equal(await transcribeAudio(new Blob(['x'])), 'hello asr')
    const out = await synthesizeAudio('hi', new AbortController().signal)
    assert.equal(out.kind, 'audio')
    assert.equal(urls[0], 'https://voice.example/v1/audio/transcriptions')
    assert.equal(urls[1], 'https://voice.example/v1/audio/speech')
  } finally {
    settings.setVoiceService(settings.DEFAULT_VOICE_SERVICE)
    globalThis.fetch = original
  }
})
test('voice settings normalize legacy system ASR while keeping system TTS', async () => {
  const settings = await import('../../settings.js')
  const normalized = settings.normalizeVoiceService({ asr: 'system', tts: 'system' })
  assert.equal(normalized.asr, 'deepseek')
  assert.equal(normalized.tts, 'system')
})
test('search service adapter: custom endpoint query and result parsing', async () => {
  const settings = await import('../../settings.js')
  const { searchWeb, formatSearchContext } = await import('../../search/service.js')
  const original = globalThis.fetch
  let got = ''
  globalThis.fetch = (async (url: string | URL | Request) => { got = String(url); return new Response(JSON.stringify({ results: [{ title: 'T', url: 'https://example.com/a', snippet: 'S' }] })) }) as typeof fetch
  settings.setSearchService({ provider: 'custom', endpoint: 'https://search.example/q', apiKey: 'sk' })
  try { const r = await searchWeb('hello'); assert.equal(r.results[0].url, 'https://example.com/a'); assert.ok(got.includes('q=hello')); assert.ok(formatSearchContext(r).includes('[1] T')) } finally { settings.setSearchService(settings.DEFAULT_SEARCH_SERVICE); globalThis.fetch = original }
})
test('generic auto-title fallback from first question', async () => {
  const { deriveTitleFromQuestion } = await import('../../chat/title.js')
  assert.equal(deriveTitleFromQuestion('  hello   world  '), 'hello world')
  assert.equal(deriveTitleFromQuestion('a'.repeat(30)).length, 25)
  assert.equal(deriveTitleFromQuestion('   '), '')
})
test('reasoning_effort maps cleanly per protocol and is stripped for DeepSeek native', async () => {
  const { streamMessage } = await import('../client.js')
  const req = body({ thinking: { type: 'enabled' }, reasoning_effort: 'high' })
  const gmPayload = (await import('../gemini.js')).toGeminiPayload(req)
  assert.deepEqual((gmPayload.generationConfig as Record<string, unknown>).thinkingConfig, {
    includeThoughts: true,
    thinkingBudget: 8192,
  })

  const original = globalThis.fetch
  const bodies: Record<string, unknown>[] = []
  globalThis.fetch = (async (url: string | URL | Request, init?: RequestInit) => {
    bodies.push(JSON.parse(String(init?.body)) as Record<string, unknown>)
    if (String(url).includes('/anthropic/v1/messages')) {
      return sse(['event: message_stop\ndata: {"type":"message_stop"}'])
    }
    if (String(url).includes('/v1/messages')) {
      return sse(['event: message_stop\ndata: {"type":"message_stop"}'])
    }
    return sse(['data: {"id":"1","choices":[{"index":0,"delta":{"content":"ok"},"finish_reason":"stop"}]}', 'data: [DONE]'])
  }) as typeof fetch
  try {
    await collect(streamOpenAIMessage('sk', req, new AbortController().signal, 'https://api.example.com/v1'))
    await collect(streamAnthropicMessage('sk-ant', req, new AbortController().signal, 'https://api.anthropic.com'))
    await collect(streamMessage('sk-ds', req, new AbortController().signal, 'https://api.deepseek.com'))
    assert.equal(bodies[0].reasoning_effort, 'high')
    assert.deepEqual(bodies[1].thinking, { type: 'enabled', budget_tokens: 10240 })
    assert.equal(Number(bodies[1].max_tokens) >= 10240 + 2048, true)
    assert.equal('reasoning_effort' in bodies[2], false)
  } finally {
    globalThis.fetch = original
  }
})
