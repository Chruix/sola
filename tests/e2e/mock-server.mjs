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
  if (req.method === 'POST' && req.url === '/v1/chat/completions') {
    let raw = ''; req.on('data', c => raw += c)
    req.on('end', async () => {
      try { last = { body: JSON.parse(raw), url: req.url, headers: req.headers } } catch { last = { body: raw } }
      const body = last.body ?? {}
      const lastUser = [...(body.messages ?? [])].reverse().find(m => m.role === 'user')
      const text = typeof lastUser?.content === 'string' ? lastUser.content : ''
      if (text.includes('__error__')) { json(res, 500, { error: { message: 'mock upstream failure' } }); return }
      res.writeHead(200, { ...cors, 'Content-Type': 'text/event-stream', 'Cache-Control': 'no-cache' })
      const chunk = o => res.write('data: ' + JSON.stringify(o) + '\n\n')
      chunk({ id: 'chatcmpl-e2e', model: 'mock-gpt', choices: [{ index: 0, delta: { role: 'assistant', reasoning_content: '我先想一想。' } }] })
      chunk({ id: 'chatcmpl-e2e', model: 'mock-gpt', choices: [{ index: 0, delta: { content: '这是 OpenAI 兼容模拟回答：' + text } }] })
      chunk({ id: 'chatcmpl-e2e', model: 'mock-gpt', choices: [{ index: 0, delta: {}, finish_reason: 'stop' }], usage: { prompt_tokens: 11, completion_tokens: 7 } })
      res.write('data: [DONE]\n\n'); res.end()
    }); return
  }
  json(res, 404, { error: { message: 'not found' } })
}).listen(PORT, '127.0.0.1', () => console.log('mock-openai-e2e on ' + PORT))