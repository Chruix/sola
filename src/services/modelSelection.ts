/**
 * 把「获取可用模型」的勾选结果合并回当前模型列表：
 * - 回复中出现的模型：勾选则保留/加入，取消勾选则从列表移除；
 * - 回复中未列出的已配置模型：原样保留，不会被这一次发现误删；
 * - 重复候选只保留一份。
 */
export const mergeModelSelection = (
  configured: readonly string[],
  candidates: readonly string[],
  checked: readonly string[]
): string[] => {
  const uniqueCandidates = [...new Set(candidates)]
  const candidateSet = new Set(uniqueCandidates)
  const checkedSet = new Set(checked)
  const kept = configured.filter(
    (model) => !candidateSet.has(model) || checkedSet.has(model)
  )
  const additions = uniqueCandidates.filter(
    (model) => checkedSet.has(model) && !configured.includes(model)
  )
  return [...new Set([...kept, ...additions])]
}
