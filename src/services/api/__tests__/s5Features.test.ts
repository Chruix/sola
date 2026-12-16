import test from 'node:test'
import assert from 'node:assert/strict'
import { decryptSnapshot, encryptSnapshot, webDavAuthHeaders, webDavSnapshotUrl } from '../../sync/encryptedSync.js'
import { computeRmsEnergy, VadTracker } from '../../voice/vadVoice.js'
import { splitTtsSentences } from '../../speech/readAloud.js'
import { parseOllamaTags, parseOpenAIModels } from '../localDiscovery.js'
import { callMcpTool, listMcpTools } from '../../tools/mcpClient.js'

test('AES-256-GCM snapshot round-trip, wrong passphrase & invalid header rejection', async () => {
  const payload = new TextEncoder().encode('Sola encrypted history backup payload')
  const encrypted = await encryptSnapshot(payload, 'correct-horse-battery')
  assert.equal(new TextDecoder().decode(encrypted.subarray(0, 4)), 'SOL1')

  const decrypted = await decryptSnapshot(encrypted, 'correct-horse-battery')
  assert.deepEqual(decrypted, payload)

  await assert.rejects(() => decryptSnapshot(encrypted, 'wrong-passphrase'))
  await assert.rejects(() => decryptSnapshot(new Uint8Array(64), 'correct-horse-battery'))
  assert.equal(webDavSnapshotUrl('https://dav.example.com/root/', '/snap.enc'), 'https://dav.example.com/root/snap.enc')
  assert.match(webDavAuthHeaders('alice', 'secret').Authorization, /^Basic /)
})

test('computeRmsEnergy & VadTracker transitions cover speech_start, speech_end and barge_in', () => {
  const silence = new Uint8Array(64).fill(128)
  const loud = new Uint8Array(64).map((_, i) => (i % 2 === 0 ? 220 : 36))
  assert.equal(computeRmsEnergy(silence), 0)
  assert.ok(computeRmsEnergy(loud) > 0.5)

  const vad = new VadTracker({ speechThreshold: 0.05, bargeInThreshold: 0.1, silenceMs: 500, minSpeechMs: 200 })
  assert.equal(vad.step(0.01, 0), null)
  assert.equal(vad.step(0.2, 100, true), 'barge_in')
  assert.equal(vad.step(0.2, 400, false), null)
  assert.equal(vad.step(0.01, 1000, false), 'speech_end')

  vad.reset()
  assert.equal(vad.step(0.08, 2000, false), 'speech_start')
})

test('splitTtsSentences splits multi-sentence text cleanly and merges short fragments', () => {
  const parts = splitTtsSentences('你好。欢迎使用 Sola，今天有什么可以帮你的？这是第二句！Done.')
  assert.ok(parts.length >= 2)
  assert.ok(parts[0].includes('你好'))
  assert.deepEqual(splitTtsSentences('   '), [])
})

test('parseOllamaTags & parseOpenAIModels extract unique model IDs', () => {
  assert.deepEqual(
    parseOllamaTags({ models: [{ name: 'qwen2.5:7b' }, { model: 'llama3.2' }, { name: 'qwen2.5:7b' }] }),
    ['qwen2.5:7b', 'llama3.2']
  )
  assert.deepEqual(
    parseOpenAIModels({ data: [{ id: 'local-1' }, { id: 'local-2' }, { id: 'local-1' }] }),
    ['local-1', 'local-2']
  )
})

test('listMcpTools & callMcpTool exchange JSON-RPC 2.0 payloads', async () => {
  const originalFetch = globalThis.fetch
  const calls: string[] = []
  globalThis.fetch = (async (_url: RequestInfo | URL, init?: RequestInit) => {
    const req = JSON.parse(String(init?.body ?? '{}')) as { method: string; id: number }
    calls.push(req.method)
    if (req.method === 'tools/list') {
      return new Response(
        JSON.stringify({ jsonrpc: '2.0', id: req.id, result: { tools: [{ name: 'echo_time', description: 'Time' }] } }),
        { status: 200, headers: { 'Content-Type': 'application/json' } }
      )
    }
    return new Response(
      JSON.stringify({ jsonrpc: '2.0', id: req.id, result: { content: [{ type: 'text', text: '12:00 UTC' }] } }),
      { status: 200, headers: { 'Content-Type': 'application/json' } }
    )
  }) as typeof fetch

  try {
    const tools = await listMcpTools('https://mcp.example.com/rpc', 'tok')
    assert.deepEqual(tools.map((t) => t.name), ['echo_time'])
    const output = await callMcpTool('https://mcp.example.com/rpc', 'tok', 'echo_time', {})
    assert.equal(output, '12:00 UTC')
    assert.deepEqual(calls, ['tools/list', 'tools/call'])
  } finally {
    globalThis.fetch = originalFetch
  }
})

test('persistApiConfigs redacts key when native secure storage succeeds and falls back to localStorage when it fails', async () => {
  ;(globalThis as typeof globalThis & { __API_ORIGIN__?: string }).__API_ORIGIN__ = 'https://api.deepseek.com'
  const store = new Map<string, string>()
  const originalLocalStorage = globalThis.localStorage
  const scope = globalThis as typeof globalThis & {
    __chatDemoSecureStorage?: { get: (k: string) => string; set: (k: string, v: string) => boolean | string | undefined }
  }
  const originalBridge = scope.__chatDemoSecureStorage

  Object.defineProperty(globalThis, 'localStorage', {
    configurable: true,
    value: {
      getItem: (k: string) => store.get(k) ?? null,
      setItem: (k: string, v: string) => { store.set(k, v) },
      removeItem: (k: string) => { store.delete(k) },
    },
  })

  try {
    const { persistApiConfigs, normalizeApiConfig } = await import('../../settings.js')
    const cfg = {
      id: 'k-test',
      name: 'DeepSeek',
      protocol: 'deepseek' as const,
      origin: 'https://api.deepseek.com',
      apiKey: 'sk-secret-123',
      models: ['deepseek-flash'],
      model: 'deepseek-flash',
    }

    // 1. 原生安全存储可用且回读匹配：localStorage 脱敏为空，加载时从原生桥恢复
    const keychain = new Map<string, string>()
    scope.__chatDemoSecureStorage = {
      get: (k) => keychain.get(k) ?? '',
      set: (k, v) => {
        if (v) { keychain.set(k, v) } else { keychain.delete(k) }
        return true
      },
    }
    persistApiConfigs([cfg])
    const savedGood = JSON.parse(store.get('chat-demo:api-configs') ?? '[]') as { apiKey?: string }[]
    assert.equal(savedGood[0]?.apiKey, '')
    assert.equal(normalizeApiConfig(savedGood[0])?.apiKey, 'sk-secret-123')

    // 2. 原生安全存储失败（模拟侧载无 Keychain 权限 -34018）：保留 key 于 localStorage 不丢失
    scope.__chatDemoSecureStorage = {
      get: () => '',
      set: () => false,
    }
    persistApiConfigs([cfg])
    const savedFallback = JSON.parse(store.get('chat-demo:api-configs') ?? '[]') as { apiKey?: string }[]
    assert.equal(savedFallback[0]?.apiKey, 'sk-secret-123')
    assert.equal(normalizeApiConfig(savedFallback[0])?.apiKey, 'sk-secret-123')
  } finally {
    Object.defineProperty(globalThis, 'localStorage', { configurable: true, value: originalLocalStorage })
    scope.__chatDemoSecureStorage = originalBridge
  }
})
