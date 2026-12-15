export type McpTool = {
  name: string
  description?: string
  inputSchema?: Record<string, unknown>
}

const isRecord = (value: unknown): value is Record<string, unknown> =>
  typeof value === 'object' && value !== null

let rpcId = 0

const callMcpRpc = async (
  endpoint: string,
  apiKey: string,
  method: string,
  params: Record<string, unknown>,
  signal?: AbortSignal
): Promise<unknown> => {
  const url = endpoint.trim()
  if (!url) {
    throw new Error('MCP endpoint is empty')
  }
  const response = await fetch(url, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      ...(apiKey.trim() ? { Authorization: `Bearer ${apiKey.trim()}` } : {}),
    },
    body: JSON.stringify({ jsonrpc: '2.0', id: ++rpcId, method, params }),
    signal,
  })
  if (!response.ok) {
    throw new Error(`MCP HTTP ${response.status}`)
  }
  const body: unknown = await response.json()
  if (isRecord(body) && isRecord(body.error)) {
    const msg = typeof body.error.message === 'string' ? body.error.message : 'MCP RPC error'
    throw new Error(msg)
  }
  return isRecord(body) ? body.result : undefined
}

export const listMcpTools = async (
  endpoint: string,
  apiKey: string,
  signal?: AbortSignal
): Promise<McpTool[]> => {
  const result = await callMcpRpc(endpoint, apiKey, 'tools/list', {}, signal)
  if (!isRecord(result) || !Array.isArray(result.tools)) {
    return []
  }
  return result.tools.flatMap((item): McpTool[] => {
    if (!isRecord(item) || typeof item.name !== 'string' || !item.name.trim()) {
      return []
    }
    return [
      {
        name: item.name.trim(),
        description: typeof item.description === 'string' ? item.description : undefined,
        inputSchema: isRecord(item.inputSchema) ? item.inputSchema : undefined,
      },
    ]
  })
}

export const callMcpTool = async (
  endpoint: string,
  apiKey: string,
  name: string,
  args: Record<string, unknown>,
  signal?: AbortSignal
): Promise<string> => {
  const result = await callMcpRpc(endpoint, apiKey, 'tools/call', { name, arguments: args }, signal)
  if (typeof result === 'string') {
    return result
  }
  if (isRecord(result) && Array.isArray(result.content)) {
    const parts = result.content
      .map((item) => (isRecord(item) && typeof item.text === 'string' ? item.text : ''))
      .filter(Boolean)
    if (parts.length > 0) {
      return parts.join('\n')
    }
  }
  return JSON.stringify(result ?? '')
}
