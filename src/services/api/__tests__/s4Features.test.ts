import test from 'node:test'
import assert from 'node:assert/strict'
import { groupSessions } from '../../chat/sessionGroups.js'
import { toRequestMessages } from '../../chat/reply.js'
import { formatSessionMarkdown } from '../../chat/exportSingle.js'
import { estimateUsageCost, formatEstimatedCost } from '../../chat/pricing.js'
import { streamChatMessage } from '../client.js'
import type { AssistantMessage, Session, SessionSummary, UserMessage } from '../../chat/types.js'

const makeUser = (id: string, content: string): UserMessage => ({
  id,
  role: 'user',
  content,
  files: [],
  createdAt: 1000,
})

const makeAssistant = (id: string, text: string, model = 'deepseek-chat'): AssistantMessage => ({
  id,
  role: 'assistant',
  createdAt: 2000,
  model,
  prefix: true,
  status: 'done',
  blocks: [{ type: 'text', text }],
})

test('groupSessions puts pinned sessions into top pinned group', () => {
  const now = new Date('2026-12-16T12:00:00Z').getTime()
  const sessions: SessionSummary[] = [
    { id: '1', title: 'Pinned', createdAt: now, updatedAt: now - 10 * 86_400_000, pinned: true },
    { id: '2', title: 'Today', createdAt: now, updatedAt: now - 1000 },
    { id: '3', title: 'Yesterday', createdAt: now, updatedAt: now - 86_400_000 },
  ]
  const groups = groupSessions(sessions, now, (k) => String(k))
  assert.equal(groups[0].key, 'pinned')
  assert.deepEqual(groups[0].sessions.map((s) => s.id), ['1'])
  assert.equal(groups[1].key, 'sessionHistoryTimelineLabelToday')
  assert.equal(groups[2].key, 'sessionHistoryTimelineLabelYesterday')
})

test('toRequestMessages injects compactedSummary and skips compacted rounds', () => {
  const u1 = makeUser('u1', 'first question')
  const a1 = makeAssistant('a1', 'first answer')
  const u2 = makeUser('u2', 'second question')
  const a2 = makeAssistant('a2', 'second answer')
  const u3 = makeUser('u3', 'third question')
  const params = toRequestMessages(
    [u1, a1, u2, a2],
    u3,
    undefined,
    false,
    undefined,
    undefined,
    undefined,
    null,
    { throughMessageId: 'a1', text: 'Round 1 concise summary.' }
  )
  assert.equal(params[0].role, 'user')
  assert.match(String(params[0].content), /\[此前对话摘要\]/)
  assert.match(String(params[0].content), /Round 1 concise summary\./)
  assert.equal(params[1].role, 'assistant')
  assert.equal(params[2].content, 'second question')
  assert.equal(params[4].content, 'third question')
})

test('formatSessionMarkdown renders visible turns cleanly and skips refused replies', () => {
  const session: Session = {
    id: 's1',
    title: 'Design Notes',
    createdAt: 1700000000000,
    updatedAt: 1700000001000,
    messages: [
      makeUser('u1', 'Hello Sola'),
      makeAssistant('a1', 'Hi there!', 'gpt-4o'),
      makeUser('u2', 'Blocked query'),
      { ...makeAssistant('a2', 'Ignored text'), stopReason: 'refusal' },
    ],
  }
  const md = formatSessionMarkdown(session)
  assert.match(md, /^# Design Notes/m)
  assert.match(md, /## User\n\nHello Sola/)
  assert.match(md, /## Sola \(gpt-4o\)\n\nHi there!/)
  assert.doesNotMatch(md, /Ignored text/)
})

test('estimateUsageCost computes cost for known models and returns null for unknown', () => {
  const usd = estimateUsageCost('gpt-4o-mini-2024', {
    input_tokens: 1000,
    output_tokens: 600,
    cache_creation_input_tokens: 0,
    cache_read_input_tokens: 0,
  })
  assert.ok(usd !== null)
  assert.ok(Math.abs(usd - 0.00051) < 1e-9)
  assert.equal(formatEstimatedCost(usd), '~$0.0005')
  assert.equal(
    estimateUsageCost('unknown-custom-model', {
      input_tokens: 100,
      output_tokens: 100,
      cache_creation_input_tokens: 0,
      cache_read_input_tokens: 0,
    }),
    null
  )
})

test('streamChatMessage respects configOverride origin and protocol', async () => {
  const originalFetch = globalThis.fetch
  let calledUrl = ''
  globalThis.fetch = (async (input: RequestInfo | URL) => {
    calledUrl = String(input)
    const sse =
      'data: {"id":"1","model":"mock-b","choices":[{"index":0,"delta":{"content":"override ok"}}]}\n\n' +
      'data: {"id":"1","model":"mock-b","choices":[{"index":0,"delta":{},"finish_reason":"stop"}]}\n\n' +
      'data: [DONE]\n\n'
    return new Response(sse, {
      status: 200,
      headers: { 'Content-Type': 'text/event-stream' },
    })
  }) as typeof fetch

  try {
    let text = ''
    for await (const ev of streamChatMessage(
      'override-key',
      {
        model: 'mock-b',
        system: 'sys',
        messages: [{ role: 'user', content: 'hi' }],
        thinking: { type: 'disabled' },
        safety_check: { level: 'high' },
      },
      new AbortController().signal,
      {
        id: 'cfg-b',
        name: 'Alt',
        protocol: 'openai',
        origin: 'https://alt.example.com/v1',
        apiKey: 'override-key',
        models: ['mock-b'],
        model: 'mock-b',
      }
    )) {
      if (ev.type === 'content_block_delta' && ev.delta.type === 'text_delta') {
        text += ev.delta.text
      }
    }
    assert.equal(calledUrl, 'https://alt.example.com/v1/chat/completions')
    assert.equal(text, 'override ok')
  } finally {
    globalThis.fetch = originalFetch
  }
})
