import http from 'node:http'

const PORT = Number(process.env.MOCK_OPENAI_PORT ?? 18081)
let last = null
const cors = { 'Access-Control-Allow-Origin': '*', 'Access-Control-Allow-Headers': '*', 'Access-Control-Allow-Methods': 'GET, POST, OPTIONS' }
const json = (res, status, body) => { res.writeHead(status, { ...cors, 'Content-Type': 'application/json' }); res.end(JSON.stringify(body)) }

http.createServer((req, res) => {
  if (req.method === 'OPTIONS') { res.writeHead(204, cors); res.end(); return }
  if (req.url === '/health') { json(res, 200, { ok: true }); return }
  if (req.method === 'GET' && req.url.startsWith('/search')) { json(res, 200, { results: [{ title: 'Search Result A', url: 'http://127.0.0.1:18081/page', snippet: 'snippet A' }] }); return }
  if (req.method === 'GET' && req.url === '/page') { res.writeHead(200, { ...cors, 'Content-Type': 'text/html' }); res.end('<html><head><title>Search Page</title></head><body><p>This is page content A</p></body></html>'); return }
  if (req.url === '/__last') { json(res, 200, last); return }
  if (req.url === '/__reset') { last = null; json(res, 200, { ok: true }); return }
  if (req.method === 'GET' && req.url === '/v1/models') {
    json(res, 200, { object: 'list', data: [{ id: 'mock-gpt' }, { id: 'mock-reasoner' }] }); return
  }
  if (req.method === 'POST' && req.url === '/mcp') {
    let raw = ''; req.on('data', c => raw += c)
    req.on('end', () => {
      let rpc = {}
      try { rpc = JSON.parse(raw) } catch {}
      if (rpc.method === 'tools/list') {
        json(res, 200, { jsonrpc: '2.0', id: rpc.id ?? 1, result: { tools: [{ name: 'echo_time', description: 'Return mock time' }] } })
        return
      }
      if (rpc.method === 'tools/call') {
        json(res, 200, { jsonrpc: '2.0', id: rpc.id ?? 1, result: { content: [{ type: 'text', text: 'mock-mcp-result:ok' }] } })
        return
      }
      json(res, 200, { jsonrpc: '2.0', id: rpc.id ?? 1, result: {} })
    }); return
  }
  if (req.method === 'POST' && req.url === '/anthropic/v1/messages') {
    let raw = ''; req.on('data', c => raw += c)
    req.on('end', () => {
      try { last = { body: JSON.parse(raw), url: req.url, headers: req.headers } } catch { last = { body: raw } }
      const b = last.body ?? {}
      if (b.model === 'deepseek-v4-pro' && ((Array.isArray(b.tools) && b.tools.length > 0) || b.title)) {
        json(res, 400, { error: { message: 'The server-side tool calls (deepseek_web_search, deepseek_read_url) and the title generation feature are unavailable for model deepseek-v4-pro. Please use deepseek-flash instead.' } })
        return
      }
      res.writeHead(200, { ...cors, 'Content-Type': 'text/event-stream', 'Cache-Control': 'no-cache' })
      const ev = (name, obj) => res.write('event: ' + name + '\ndata: ' + JSON.stringify(obj) + '\n\n')
      ev('message_start', { type: 'message_start', message: { id: 'msg_mock_v4', model: b.model, usage: { input_tokens: 5, output_tokens: 0 } } })
      ev('content_block_start', { type: 'content_block_start', index: 0, content_block: { type: 'text', text: '' } })
      ev('content_block_delta', { type: 'content_block_delta', index: 0, delta: { type: 'text_delta', text: 'DeepSeek v4-pro 模拟回答' } })
      ev('content_block_stop', { type: 'content_block_stop', index: 0 })
      ev('message_delta', { type: 'message_delta', delta: { stop_reason: 'end_turn' }, usage: { output_tokens: 4 } })
      ev('message_stop', { type: 'message_stop' })
      res.end()
    }); return
  }
  if (req.method === 'POST' && req.url === '/v1/chat/completions') {
    let raw = ''; req.on('data', c => raw += c)
    req.on('end', async () => {
      try { last = { body: JSON.parse(raw), url: req.url, headers: req.headers } } catch { last = { body: raw } }
      const body = last.body ?? {}
      const lastUser = [...(body.messages ?? [])].reverse().find(m => m.role === 'user')
      const text = typeof lastUser?.content === 'string' ? lastUser.content : ''
      if (text.includes('__error__') || text.includes('服务异常')) { json(res, 500, { error: { message: 'mock upstream failure' } }); return }
      res.writeHead(200, { ...cors, 'Content-Type': 'text/event-stream', 'Cache-Control': 'no-cache' })
      const chunk = o => res.write('data: ' + JSON.stringify(o) + '\n\n')
      chunk({ id: 'chatcmpl-e2e', model: 'mock-gpt', choices: [{ index: 0, delta: { role: 'assistant', reasoning_content: '我先想一想。' } }] })
      const rich = [
        '## 移动端检查清单',
        '',
        '保持层级清晰、触控准确，并验证深浅色模式。',
        '',
        '1. **导航与标题**：长标题保持单行截断。',
        '2. **输入与键盘**：底部操作始终留在安全区内。',
        '3. **内容渲染**：表格、代码和公式不产生横向溢出。',
        '',
        '| 模块 | 状态 | 重点 |',
        '| --- | --- | --- |',
        '| 导航 | 通过 | 44pt 命中区 |',
        '| 消息 | 通过 | 代码与公式 |',
        '',
        '```ts',
        "const bottom = 'env(safe-area-inset-bottom)'",
        '```',
        '',
        '行内公式 $E = mc^2$。',
        '',
        '$$',
        '\\int_0^1 x^2 \\, dx = \\frac{1}{3}',
        '$$',
      ].join('\n')
      const htmlSample = [
        'HTML 示例与长代码测试：',
        '',
        '```html',
        '<div id="preview-ok">Hello Live Preview</div>',
        '```',
        '',
        '```ts',
        ...Array.from({ length: 28 }, (_, i) => `const line_${i + 1} = ${i + 1}`),
        '```',
      ].join('\n')
      const content = text.includes('__html__')
        ? htmlSample
        : text.includes('__rich__') || text.includes('表格、代码和公式')
          ? rich
          : `这是 OpenAI 兼容模拟回答：${text}${body.model && body.model !== 'mock-gpt' ? ` [${body.model}]` : ''}`
      chunk({ id: 'chatcmpl-e2e', model: 'mock-gpt', choices: [{ index: 0, delta: { content } }] })
      chunk({ id: 'chatcmpl-e2e', model: 'mock-gpt', choices: [{ index: 0, delta: {}, finish_reason: 'stop' }], usage: { prompt_tokens: 11, completion_tokens: 7 } })
      res.write('data: [DONE]\n\n'); res.end()
    }); return
  }
  json(res, 404, { error: { message: 'not found' } })
}).listen(PORT, '127.0.0.1', () => console.log('mock-openai-e2e on ' + PORT))
