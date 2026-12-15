import type { MessageUsage } from '../api/types.js'

export type ModelPrice = {
  inputPerMillion: number
  outputPerMillion: number
}

const KNOWN_MODEL_PRICING: readonly [string, ModelPrice][] = [
  ['deepseek-v4-pro', { inputPerMillion: 0.56, outputPerMillion: 1.68 }],
  ['deepseek-reasoner', { inputPerMillion: 0.55, outputPerMillion: 2.19 }],
  ['deepseek-flash', { inputPerMillion: 0.14, outputPerMillion: 0.28 }],
  ['deepseek-chat', { inputPerMillion: 0.27, outputPerMillion: 1.1 }],
  ['gpt-4o-mini', { inputPerMillion: 0.15, outputPerMillion: 0.6 }],
  ['gpt-4o', { inputPerMillion: 2.5, outputPerMillion: 10 }],
  ['gpt-4.1-mini', { inputPerMillion: 0.4, outputPerMillion: 1.6 }],
  ['gpt-4.1', { inputPerMillion: 2, outputPerMillion: 8 }],
  ['claude-3-5-haiku', { inputPerMillion: 0.8, outputPerMillion: 4 }],
  ['claude-3-5-sonnet', { inputPerMillion: 3, outputPerMillion: 15 }],
  ['claude-sonnet-4', { inputPerMillion: 3, outputPerMillion: 15 }],
  ['gemini-2.5-flash', { inputPerMillion: 0.15, outputPerMillion: 0.6 }],
  ['gemini-2.5-pro', { inputPerMillion: 1.25, outputPerMillion: 10 }],
]

export const findModelPrice = (
  model: string | null | undefined,
  customPricing?: Record<string, ModelPrice>
): ModelPrice | null => {
  if (!model) {
    return null
  }
  const normalized = model.trim().toLowerCase()
  if (customPricing?.[model]) {
    return customPricing[model]
  }
  if (customPricing?.[normalized]) {
    return customPricing[normalized]
  }
  for (const [prefix, price] of KNOWN_MODEL_PRICING) {
    if (normalized === prefix || normalized.startsWith(`${prefix}-`)) {
      return price
    }
  }
  return null
}

/** 仅在已知或自定义模型单价时估算费用（USD），未知模型返回 null，绝不伪造数字。 */
export const estimateUsageCost = (
  model: string | null | undefined,
  usage?: MessageUsage,
  customPricing?: Record<string, ModelPrice>
): number | null => {
  if (!usage) {
    return null
  }
  const price = findModelPrice(model, customPricing)
  if (!price) {
    return null
  }
  return (
    (usage.input_tokens * price.inputPerMillion + usage.output_tokens * price.outputPerMillion) /
    1_000_000
  )
}

export const formatEstimatedCost = (usd: number): string =>
  usd < 0.0001 ? '<$0.0001' : usd < 0.01 ? `~$${usd.toFixed(4)}` : `~$${usd.toFixed(3)}`
