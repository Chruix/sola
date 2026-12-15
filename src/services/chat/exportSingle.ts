import { getVisibleMessages } from './branches.js'
import { getReplyText } from './reply.js'
import type { Session } from './types.js'

/** 将单条会话的当前可见分支导出为干净的 Markdown 文本。 */
export const formatSessionMarkdown = (session: Session): string => {
  const title = session.title.trim() || 'Sola'
  const created = new Date(session.createdAt).toLocaleString()
  const lines: string[] = [`# ${title}`, '', `> Exported from Sola · ${created}`, '']
  for (const message of getVisibleMessages(session)) {
    if (message.role === 'user') {
      lines.push('## User', '')
      if (message.files.length > 0) {
        lines.push(`*Attachments: ${message.files.map((f) => f.name).join(', ')}*`, '')
      }
      if (message.content.trim()) {
        lines.push(message.content.trim(), '')
      }
    } else {
      if (message.stopReason === 'refusal') {
        continue
      }
      const header = message.model ? `## Sola (${message.model})` : '## Sola'
      const text = getReplyText(message).trim()
      if (!text) {
        continue
      }
      lines.push(header, '', text, '')
    }
  }
  return `${lines.join('\n').trimEnd()}\n`
}

export const triggerBlobDownload = (blob: Blob, filename: string) => {
  const url = URL.createObjectURL(blob)
  const link = document.createElement('a')
  link.href = url
  link.download = filename
  document.body.appendChild(link)
  link.click()
  link.remove()
  window.setTimeout(() => URL.revokeObjectURL(url), 1000)
}

export const downloadSessionMarkdown = (session: Session) => {
  const safeName = (session.title.trim() || 'sola-chat')
    .replace(/[\\/:*?"<>|]/g, '-')
    .slice(0, 48)
  const md = formatSessionMarkdown(session)
  triggerBlobDownload(new Blob([md], { type: 'text/markdown;charset=utf-8' }), `${safeName}.md`)
}

const wrapTextLines = (
  ctx: CanvasRenderingContext2D,
  text: string,
  maxWidth: number,
  maxLines: number
): string[] => {
  const paragraphs = text.replace(/\r\n/g, '\n').split('\n')
  const out: string[] = []
  for (const para of paragraphs) {
    if (!para.trim()) {
      if (out.length > 0 && out[out.length - 1] !== '') {
        out.push('')
      }
      continue
    }
    let line = ''
    for (const ch of para) {
      const next = line + ch
      if (ctx.measureText(next).width > maxWidth && line) {
        out.push(line)
        line = ch
        if (out.length >= maxLines) {
          out[out.length - 1] = `${out[out.length - 1].slice(0, -1)}…`
          return out
        }
      } else {
        line = next
      }
    }
    if (line) {
      out.push(line)
      if (out.length >= maxLines) {
        return out
      }
    }
  }
  return out
}

/** 生成 2x 高分极简黑白灰长图分享卡片（data URL PNG）。 */
export const renderShareCardDataUrl = ({
  title,
  question,
  answer,
  model,
  dark,
}: {
  title: string
  question: string
  answer: string
  model?: string | null
  dark: boolean
}): string => {
  const width = 760
  const padding = 48
  const innerWidth = width - padding * 2
  const canvas = document.createElement('canvas')
  const ctx = canvas.getContext('2d')
  if (!ctx) {
    return ''
  }

  const fontBody = '-apple-system, BlinkMacSystemFont, "SF Pro Text", "PingFang SC", sans-serif'
  ctx.font = `600 22px ${fontBody}`
  const qLines = question.trim() ? wrapTextLines(ctx, question.trim(), innerWidth - 28, 6) : []
  ctx.font = `400 21px ${fontBody}`
  const aLines = wrapTextLines(ctx, answer.trim(), innerWidth, 34)

  const headerH = 54
  const qBlockH = qLines.length > 0 ? qLines.length * 32 + 32 : 0
  const aBlockH = Math.max(120, aLines.length * 32 + 20)
  const footerH = 54
  const height = padding * 2 + headerH + qBlockH + aBlockH + footerH

  const dpr = 2
  canvas.width = width * dpr
  canvas.height = height * dpr
  ctx.scale(dpr, dpr)

  const bg = dark ? '#000000' : '#FFFFFF'
  const surface = dark ? '#161618' : '#F6F6F7'
  const textPrimary = dark ? '#F4F3EF' : '#141416'
  const textSecondary = dark ? '#9B9B9F' : '#6A6A6E'
  const border = dark ? 'rgba(255,255,255,0.12)' : 'rgba(20,20,22,0.1)'

  ctx.fillStyle = bg
  ctx.fillRect(0, 0, width, height)

  // Header
  let y = padding
  ctx.fillStyle = textPrimary
  ctx.font = `600 22px ${fontBody}`
  ctx.fillText(title.trim().slice(0, 32) || 'Sola', padding, y + 22)
  if (model) {
    ctx.fillStyle = textSecondary
    ctx.font = `500 15px ${fontBody}`
    ctx.textAlign = 'right'
    ctx.fillText(model, width - padding, y + 20)
    ctx.textAlign = 'left'
  }
  y += headerH

  ctx.strokeStyle = border
  ctx.lineWidth = 1
  ctx.beginPath()
  ctx.moveTo(padding, y - 16)
  ctx.lineTo(width - padding, y - 16)
  ctx.stroke()

  // Question pill
  if (qLines.length > 0) {
    ctx.fillStyle = surface
    const r = 16
    const qBoxH = qLines.length * 32 + 24
    ctx.beginPath()
    ctx.roundRect(padding, y, innerWidth, qBoxH, r)
    ctx.fill()

    ctx.fillStyle = textPrimary
    ctx.font = `600 20px ${fontBody}`
    qLines.forEach((line, i) => {
      ctx.fillText(line, padding + 16, y + 32 + i * 32)
    })
    y += qBoxH + 24
  }

  // Answer text
  ctx.fillStyle = textPrimary
  ctx.font = `400 20px ${fontBody}`
  aLines.forEach((line, i) => {
    if (line) {
      ctx.fillText(line, padding, y + 24 + i * 32)
    }
  })
  y += aBlockH

  // Footer
  ctx.strokeStyle = border
  ctx.beginPath()
  ctx.moveTo(padding, height - padding - 36)
  ctx.lineTo(width - padding, height - padding - 36)
  ctx.stroke()
  ctx.fillStyle = textSecondary
  ctx.font = `500 15px ${fontBody}`
  ctx.fillText('Sola · 素语', padding, height - padding - 10)
  ctx.textAlign = 'right'
  ctx.fillText(new Date().toLocaleDateString(), width - padding, height - padding - 10)

  return canvas.toDataURL('image/png')
}
