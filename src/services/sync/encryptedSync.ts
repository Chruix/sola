const MAGIC = new Uint8Array([0x53, 0x4f, 0x4c, 0x31, 0x01]) // "SOL1" + version 1
const SALT_LEN = 16
const IV_LEN = 12
const PBKDF2_ITERATIONS = 120_000

const getCrypto = (): Crypto => {
  if (!globalThis.crypto?.subtle) {
    throw new Error('Web Crypto API is unavailable in this environment')
  }
  return globalThis.crypto
}

const deriveAesKey = async (
  passphrase: string,
  salt: Uint8Array<ArrayBuffer>,
  usage: 'encrypt' | 'decrypt'
): Promise<CryptoKey> => {
  const cryptoApi = getCrypto()
  const keyMaterial = await cryptoApi.subtle.importKey(
    'raw',
    new TextEncoder().encode(passphrase),
    'PBKDF2',
    false,
    ['deriveKey']
  )
  return cryptoApi.subtle.deriveKey(
    {
      name: 'PBKDF2',
      salt,
      iterations: PBKDF2_ITERATIONS,
      hash: 'SHA-256',
    },
    keyMaterial,
    { name: 'AES-GCM', length: 256 },
    false,
    [usage]
  )
}

/** 使用 PBKDF2-SHA256 + AES-256-GCM 端到端加密导出的历史快照。 */
export const encryptSnapshot = async (
  plain: Uint8Array,
  passphrase: string
): Promise<Uint8Array> => {
  if (!passphrase.trim()) {
    throw new Error('Passphrase is required')
  }
  const cryptoApi = getCrypto()
  const salt = cryptoApi.getRandomValues(new Uint8Array(new ArrayBuffer(SALT_LEN)))
  const iv = cryptoApi.getRandomValues(new Uint8Array(new ArrayBuffer(IV_LEN)))
  const key = await deriveAesKey(passphrase, salt, 'encrypt')
  const plainCopy = new Uint8Array(new ArrayBuffer(plain.byteLength))
  plainCopy.set(plain)
  const cipher = new Uint8Array(
    await cryptoApi.subtle.encrypt({ name: 'AES-GCM', iv }, key, plainCopy)
  )
  const out = new Uint8Array(MAGIC.length + SALT_LEN + IV_LEN + cipher.length)
  out.set(MAGIC, 0)
  out.set(salt, MAGIC.length)
  out.set(iv, MAGIC.length + SALT_LEN)
  out.set(cipher, MAGIC.length + SALT_LEN + IV_LEN)
  return out
}

/** 验证魔数与口令并解密 AES-256-GCM 快照；口令错误或格式损坏直接抛错。 */
export const decryptSnapshot = async (
  encoded: Uint8Array,
  passphrase: string
): Promise<Uint8Array> => {
  if (!passphrase.trim()) {
    throw new Error('Passphrase is required')
  }
  if (encoded.length <= MAGIC.length + SALT_LEN + IV_LEN) {
    throw new Error('Invalid encrypted snapshot format')
  }
  for (let i = 0; i < MAGIC.length; i += 1) {
    if (encoded[i] !== MAGIC[i]) {
      throw new Error('Unrecognized encrypted snapshot header')
    }
  }
  const cryptoApi = getCrypto()
  const salt = new Uint8Array(new ArrayBuffer(SALT_LEN))
  salt.set(encoded.subarray(MAGIC.length, MAGIC.length + SALT_LEN))
  const iv = new Uint8Array(new ArrayBuffer(IV_LEN))
  iv.set(encoded.subarray(MAGIC.length + SALT_LEN, MAGIC.length + SALT_LEN + IV_LEN))
  const cipherLen = encoded.length - (MAGIC.length + SALT_LEN + IV_LEN)
  const ciphertext = new Uint8Array(new ArrayBuffer(cipherLen))
  ciphertext.set(encoded.subarray(MAGIC.length + SALT_LEN + IV_LEN))
  const key = await deriveAesKey(passphrase, salt, 'decrypt')
  const plain = await cryptoApi.subtle.decrypt({ name: 'AES-GCM', iv }, key, ciphertext)
  return new Uint8Array(plain)
}

export const webDavSnapshotUrl = (endpoint: string, filename = 'sola-backup.enc'): string => {
  const base = endpoint.trim().replace(/\/+$/, '')
  const cleanFile = filename.trim().replace(/^\/+/, '') || 'sola-backup.enc'
  return `${base}/${cleanFile}`
}

export const webDavAuthHeaders = (username: string, password: string): Record<string, string> => {
  if (!username && !password) {
    return {}
  }
  const raw = `${username}:${password}`
  const bytes = new TextEncoder().encode(raw)
  let binary = ''
  for (const byte of bytes) {
    binary += String.fromCharCode(byte)
  }
  return { Authorization: `Basic ${btoa(binary)}` }
}

export const testWebDavConnection = async (
  endpoint: string,
  username: string,
  password: string,
  signal?: AbortSignal
): Promise<boolean> => {
  const url = endpoint.trim().replace(/\/+$/, '')
  if (!url) {
    throw new Error('WebDAV endpoint is empty')
  }
  const response = await fetch(url, {
    method: 'OPTIONS',
    headers: webDavAuthHeaders(username, password),
    signal,
  })
  return response.ok || response.status === 204 || response.status === 405
}

export const uploadWebDavSnapshot = async (
  endpoint: string,
  username: string,
  password: string,
  filename: string,
  payload: Uint8Array,
  signal?: AbortSignal
): Promise<void> => {
  const url = webDavSnapshotUrl(endpoint, filename)
  const body = new Uint8Array(new ArrayBuffer(payload.byteLength))
  body.set(payload)
  const response = await fetch(url, {
    method: 'PUT',
    headers: {
      ...webDavAuthHeaders(username, password),
      'Content-Type': 'application/octet-stream',
    },
    body,
    signal,
  })
  if (!response.ok) {
    throw new Error(`WebDAV upload failed (${response.status})`)
  }
}

export const downloadWebDavSnapshot = async (
  endpoint: string,
  username: string,
  password: string,
  filename: string,
  signal?: AbortSignal
): Promise<Uint8Array> => {
  const url = webDavSnapshotUrl(endpoint, filename)
  const response = await fetch(url, {
    method: 'GET',
    headers: webDavAuthHeaders(username, password),
    signal,
  })
  if (!response.ok) {
    throw new Error(`WebDAV download failed (${response.status})`)
  }
  return new Uint8Array(await response.arrayBuffer())
}
