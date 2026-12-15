import type { FileAttachment } from '../chat/types.js'
import { loadFile } from '../chat/db.js'
import { getFileExt } from '../attachments.js'

const TEXT_EXTS = new Set(['txt', 'md', 'markdown', 'json', 'csv', 'log', 'xml', 'html', 'htm', 'yaml', 'yml'])

/** 本地可解析的文档：纯文本类 / Word(docx) / PDF。不是所有格式都能读。 */
export const isLocallyParseableFile = (file: { name: string; type?: string }): boolean => {
  const ext = getFileExt(file.name)
  return TEXT_EXTS.has(ext) || ext === 'docx' || ext === 'pdf' || (file.type ?? '').startsWith('text/')
}

const readPdf = async (file: File): Promise<string> => {
  const pdfjs = await import('pdfjs-dist/legacy/build/pdf.mjs')
  if (typeof document !== 'undefined') {
    pdfjs.GlobalWorkerOptions.workerSrc = new URL('pdf.worker.min.mjs', document.baseURI).href
  }
  const loadingTask = pdfjs.getDocument({ data: new Uint8Array(await file.arrayBuffer()) })
  const doc = await loadingTask.promise
  try {
    let text = ''
    for (let i = 1; i <= doc.numPages; i += 1) {
      const page = await doc.getPage(i)
      const content = await page.getTextContent()
      text += content.items
        .map((item) => ('str' in item ? item.str : ''))
        .join(' ') + '\n'
      page.cleanup()
    }
    return text.trim()
  } finally {
    await loadingTask.destroy()
  }
}

const readDocx = async (file: File): Promise<string> => {
  const mammoth = await import('mammoth')
  const arrayBuffer = await file.arrayBuffer()
  const result = typeof window === 'undefined'
    ? await mammoth.extractRawText({ buffer: Buffer.from(arrayBuffer) })
    : await mammoth.extractRawText({ arrayBuffer })
  return result.value.trim()
}

/** 读取一个本地文档的纯文本（独立附件解析模块）；不支持格式抛错，由调用方跳过。 */
export const readLocalDocumentText = async (file: File): Promise<string> => {
  const ext = getFileExt(file.name)
  if (ext === 'pdf') {
    return readPdf(file)
  }
  if (ext === 'docx') {
    return readDocx(file)
  }
  return (await file.text()).trim()
}

/** 读取一批本地文档文本：失败单件跳过，不阻断对话。 */
export const loadLocalFileTexts = async (files: FileAttachment[], signal?: AbortSignal): Promise<Map<string, string>> => {
  const texts = new Map<string, string>()
  for (const attachment of files) {
    if (attachment.isImage || texts.has(attachment.id)) {continue}
    if (!isLocallyParseableFile(attachment)) {continue}
    try {
      if (signal?.aborted) {break}
      const blob = await loadFile(attachment.id)
      if (!blob) {continue}
      const file = new File([blob], attachment.name, { type: attachment.mimeType || blob.type })
      const text = await readLocalDocumentText(file)
      if (text) {texts.set(attachment.id, text)}
    } catch {
      // 单个文档解析失败不阻断文字对话
    }
  }
  return texts
}