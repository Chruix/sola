import assert from 'node:assert/strict'
import test from 'node:test'

const { resolveSystemPrompt, normalizeSystemPromptPresets } = await import('../../systemPrompt.js')
const { mergeModelSelection } = await import('../../modelSelection.js')

test('resolveSystemPrompt expands date, time and model variables', () => {
  const now = new Date(2026, 11, 15, 9, 5)
  assert.equal(
    resolveSystemPrompt('今天是 {{date}} {{time}}，模型 {{ model }}。', { now, model: 'mock-gpt' }),
    '今天是 2026-12-15 09:05，模型 mock-gpt。'
  )
  assert.equal(resolveSystemPrompt('{{date}} {{unknown}}', { now }), '2026-12-15 {{unknown}}')
  assert.equal(resolveSystemPrompt('{{model}}', {}), '{{model}}')
  assert.equal(resolveSystemPrompt('普通文本', { now }), '普通文本')
})

test('normalizeSystemPromptPresets drops invalid entries and repairs duplicate ids', () => {
  const normalized = normalizeSystemPromptPresets([
    { id: 'a', name: ' 翻译助手 ', content: '你是翻译助手。', updatedAt: 1 },
    { name: '', content: '没有名称' },
    { id: 'a', name: '重复 id', content: '内容', updatedAt: 2 },
    null,
  ])
  assert.equal(normalized.length, 2)
  assert.equal(normalized[0].name, '翻译助手')
  assert.equal(normalized[0].id, 'a')
  assert.notEqual(normalized[1].id, 'a')
})

test('mergeModelSelection adds checked candidates, removes unchecked candidates and keeps unlisted configured models', () => {
  assert.deepEqual(mergeModelSelection(['mock-gpt'], ['mock-gpt', 'mock-reasoner'], ['mock-gpt', 'mock-reasoner']), [
    'mock-gpt',
    'mock-reasoner',
  ])
  assert.deepEqual(mergeModelSelection(['mock-gpt', 'mock-reasoner'], ['mock-gpt', 'mock-reasoner'], ['mock-reasoner']), [
    'mock-reasoner',
  ])
  assert.deepEqual(mergeModelSelection(['local-only', 'mock-gpt'], ['mock-gpt', 'new-model'], ['new-model']), [
    'local-only',
    'new-model',
  ])
  assert.deepEqual(mergeModelSelection(['mock-gpt'], ['mock-gpt', 'mock-gpt'], []), [])
})
