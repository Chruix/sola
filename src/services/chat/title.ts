/** 通用本地自动标题：取首条提问的单行前 24 字；无可用文字时返回空串（不改标题）。 */
export const deriveTitleFromQuestion = (content: string): string => {
  const firstLine = content
    .replace(/[#>*`~_[\]()]/g, ' ')
    .replace(/\s+/g, ' ')
    .trim()
  if (!firstLine) {
    return ''
  }
  return firstLine.length > 24 ? firstLine.slice(0, 24) + '…' : firstLine
}