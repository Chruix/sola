import type { FileAttachment } from '../chat/types.js'
import { loadFile } from '../chat/db.js'
import { resizeUploadImage } from '../../utils/resizeUploadImage.js'

export type InlineImage = { mediaType: string; data: string }

const blobToBase64 = (blob: Blob): Promise<string> =>
  new Promise((resolve, reject) => {
    const reader = new FileReader()
    reader.onload = () => {
      const result = String(reader.result ?? '')
      const comma = result.indexOf(',')
      resolve(comma >= 0 ? result.slice(comma + 1) : '')
    }
    reader.onerror = () => reject(reader.error ?? new Error('Failed to read image'))
    reader.readAsDataURL(blob)
  })

/**
 * 为 vision 协议读取本地图片原件并生成 data URL 的 base64 片段（独立附件处理模块的图片分支）。
 * 不支持的格式/丢失原件时跳过；无网络请求，图片不离开本机（随请求直接发给模型服务）。
 */
export const loadInlineImages = async (
  files: FileAttachment[],
  signal?: AbortSignal
): Promise<Map<string, InlineImage>> => {
  const images = new Map<string, InlineImage>()
  for (const file of files) {
    if (!file.isImage || images.has(file.id)) {continue}
    try {
      const blob = await loadFile(file.id)
      if (!blob) {continue}
      const source = new File([blob], file.name, { type: file.mimeType || blob.type || 'image/png' })
      const resized = await resizeUploadImage(source, signal)
      images.set(file.id, {
        mediaType: resized.type || file.mimeType || 'image/png',
        data: await blobToBase64(resized),
      })
    } catch {
      // 单张图片读取失败不阻断文字对话；其余附件继续
    }
  }
  return images
}
