import { ApiError, request } from '../api/http.js'
import { useSettings } from '../settings.js'

/** 独立搜索服务适配层：不依赖具体模型协议；结果只来自服务返回，绝不凭空生成。 */

export type SearchResult = { title: string; url: string; snippet: string }
export type SearchResponse = { query: string; provider: string; results: SearchResult[] }

const toResults = (raw: unknown): SearchResult[] => {
  if (!Array.isArray(raw)) {return []}
  return raw.flatMap((item) => {
    if (typeof item !== 'object' || item === null) {return []}
    const r = item as Record<string, unknown>
    if (typeof r.url !== 'string' || !r.url) {return []}
    return [
      {
        title: typeof r.title === 'string' ? r.title : new URL(r.url).hostname,
        url: r.url,
        snippet: typeof r.snippet === 'string' ? r.snippet : typeof r.description === 'string' ? r.description : '',
      },
    ]
  })
}

/**
 * custom provider 的接口契约（文档化）：
 * GET {endpoint}?q=... → { results: [{ title, url, snippet }] } 或直接数组。
 * 不返回或解析不到结果就抛协议错误，不伪造结果。
 */
export const searchWeb = async (query: string, signal?: AbortSignal): Promise<SearchResponse> => {
  const s = useSettings.getState().searchService
  if (s.provider !== 'custom' || !s.endpoint) {
    throw new ApiError('protocol', '当前搜索服务未配置自定义搜索端点（DeepSeek 原生搜索由对应协议工具提供）')
  }
  const url = new URL(s.endpoint)
  url.searchParams.set('q', query)
  const response = await request(url.toString(), {
    method: 'GET',
    headers: s.apiKey ? { Authorization: `Bearer ${s.apiKey}` } : {},
    signal,
  })
  const body: unknown = await response.json()
  const raw = Array.isArray(body) ? body : typeof body === 'object' && body !== null && Array.isArray((body as Record<string, unknown>).results) ? (body as Record<string, unknown>).results : null
  if (!raw) {throw new ApiError('protocol', '搜索服务返回格式无效')}
  return { query, provider: 'custom', results: toResults(raw) }
}

export const readWebPage = async (url: string, signal?: AbortSignal): Promise<{ url: string; title: string; text: string }> => {
  const response = await request(url, { method: 'GET', signal })
  const html = await response.text()
  const titleMatch = /<title[^>]*>([\s\S]*?)<\/title>/i.exec(html)
  const text = html.replace(/<script[\s\S]*?<\/script>/gi, '').replace(/<style[\s\S]*?<\/style>/gi, '').replace(/<[^>]+>/g, ' ').replace(/\s+/g, ' ').trim()
  return { url, title: titleMatch ? titleMatch[1].trim() : '', text }
}
/** 把搜索结果格式化成可注入 system 的上下文（编号 + 标题 + URL + 摘要，不伪造）。 */
export const formatSearchContext = (response: SearchResponse): string => {
  if (response.results.length === 0) {return ''}
  return '\n\n[联网搜索结果：以下为搜索服务返回的原始结果，引用请标注编号与 URL]\n' + response.results.map((r, i) => `[${i + 1}] ${r.title}\n${r.url}\n${r.snippet}`).join('\n\n')
}
