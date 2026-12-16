import clsx from 'clsx'
import { useEffect, useRef, useState } from 'react'
import { createPortal } from 'react-dom'
import { useTranslate } from '../../i18n/index.js'
import { getModelCapabilities } from '../../services/api/modelCapabilities.js'
import { triggerNativeHaptic } from '../../services/nativeBridge.js'
import {
  listConfiguredModelOptions,
  selectModel,
  setAutoRead,
  setReasoningEffort,
  setSearch,
  setThinking,
  useSettings,
  type ReasoningEffort,
} from '../../services/settings.js'
import {
  IconCheck,
  IconChevronDown,
  IconChevronRight,
  IconChevronUpDown,
} from '../base/referenceIcons.js'
import { usePresence } from '../base/usePresence.js'
import styles from './ModelEffortSheet.module.css'

const EFFORT_STEPS: readonly ('off' | ReasoningEffort)[] = ['off', 'low', 'medium', 'high']

const effortFillPercent = (index: number) => `${20 + index * 26.6667}%`

/** 仿 ChatGPT iOS 底部玻璃面板 + 悬浮玻璃模型菜单：调节思考深度与切换当前模型 */
export const ModelEffortSheet = ({
  open,
  onClose,
}: {
  open: boolean
  onClose: () => void
}) => {
  const t = useTranslate()
  const { mounted, closing } = usePresence(open, 190)
  const [modelPopoverOpen, setModelPopoverOpen] = useState(false)
  const trackRef = useRef<HTMLDivElement>(null)

  const apiConfigs = useSettings((state) => state.apiConfigs)
  const activeApiId = useSettings((state) => state.activeApiId)
  const activeConfig = apiConfigs.find((item) => item.id === activeApiId) ?? apiConfigs[0]
  const thinking = useSettings((state) => state.thinking)
  const reasoningEffort = useSettings((state) => state.reasoningEffort)
  const search = useSettings((state) => state.search)
  const searchProvider = useSettings((state) => state.searchService.provider)
  const autoRead = useSettings((state) => state.autoRead)

  const capabilities = getModelCapabilities(activeConfig.protocol, activeConfig.model)
  const showSearch = capabilities.search || searchProvider === 'custom'
  const allOptions = listConfiguredModelOptions()
  const primaryOptions = allOptions.filter((opt) => opt.apiId === activeConfig.id)
  const secondaryOptions = allOptions.filter((opt) => opt.apiId !== activeConfig.id)

  const stepIndex = !thinking ? 0 : EFFORT_STEPS.indexOf(reasoningEffort)
  const activeStep = stepIndex >= 0 ? stepIndex : 2

  const effortLabel = (step: 'off' | ReasoningEffort) => {
    switch (step) {
      case 'off':
        return t('effortOff')
      case 'low':
        return t('effortLow')
      case 'high':
        return t('effortHigh')
      default:
        return t('effortMedium')
    }
  }

  useEffect(() => {
    if (!open) {
      setModelPopoverOpen(false)
      return
    }
    const onKeyDown = (event: KeyboardEvent) => {
      if (event.key === 'Escape') {
        if (modelPopoverOpen) {
          setModelPopoverOpen(false)
        } else {
          onClose()
        }
      }
    }
    window.addEventListener('keydown', onKeyDown)
    return () => window.removeEventListener('keydown', onKeyDown)
  }, [open, modelPopoverOpen, onClose])

  if (!mounted) {
    return null
  }

  const applyStep = (nextIdx: number) => {
    const clamped = Math.max(0, Math.min(3, nextIdx))
    const step = EFFORT_STEPS[clamped]
    if (step === 'off') {
      if (thinking) {
        setThinking(false)
        triggerNativeHaptic('selection')
      }
    } else {
      if (!thinking || reasoningEffort !== step) {
        setThinking(true)
        setReasoningEffort(step)
        triggerNativeHaptic('selection')
      }
    }
  }

  const stepFromPointerX = (clientX: number) => {
    const track = trackRef.current
    if (!track) {
      return
    }
    const rect = track.getBoundingClientRect()
    const ratio = Math.max(0, Math.min(1, (clientX - rect.left) / Math.max(1, rect.width)))
    applyStep(Math.round(ratio * 3))
  }

  const pickModel = (apiId: string, model: string) => {
    selectModel(apiId, model)
    triggerNativeHaptic('selection')
    setModelPopoverOpen(false)
  }

  return createPortal(
    <div
      className={styles.root}
      data-closing={closing ? 'true' : undefined}
      aria-hidden={closing || undefined}
      role="dialog"
      aria-modal="true"
      aria-label={t('modelAndEffort')}
    >
      <button type="button" className={styles.backdrop} aria-label={t('close')} onClick={onClose} />
      <button type="button" className={styles.dismissButton} aria-label={t('close')} onClick={onClose}>
        <IconChevronDown />
      </button>

      <div className={styles.stage}>
        {modelPopoverOpen ? (
          <div className={styles.popover} role="listbox" aria-label={t('modelLabel')}>
            {primaryOptions.map((opt) => {
              const selected = opt.apiId === activeConfig.id && opt.model === activeConfig.model
              return (
                <button
                  key={`${opt.apiId}:${opt.model}`}
                  type="button"
                  role="option"
                  aria-selected={selected}
                  className={styles.popoverItem}
                  onClick={() => pickModel(opt.apiId, opt.model)}
                >
                  <span className={styles.popoverCheck} aria-hidden="true">
                    {selected ? <IconCheck /> : null}
                  </span>
                  <span className={styles.popoverName}>{opt.model}</span>
                </button>
              )
            })}
            {secondaryOptions.length > 0 ? (
              <>
                <div className={styles.popoverDivider} />
                <div className={styles.popoverSection}>{t('otherModels')}</div>
                {secondaryOptions.map((opt) => (
                  <button
                    key={`${opt.apiId}:${opt.model}`}
                    type="button"
                    role="option"
                    aria-selected={false}
                    className={styles.popoverItem}
                    onClick={() => pickModel(opt.apiId, opt.model)}
                  >
                    <span className={styles.popoverCheck} aria-hidden="true" />
                    <span className={styles.popoverName}>{opt.model}</span>
                    <span className={styles.popoverMeta}>{opt.apiName}</span>
                  </button>
                ))}
              </>
            ) : null}
          </div>
        ) : null}

        <div className={styles.sheet}>
          <button
            type="button"
            className={styles.headerTrigger}
            aria-expanded={modelPopoverOpen}
            onClick={() => setModelPopoverOpen((value) => !value)}
          >
            <span className={styles.headerModel}>{activeConfig.model}</span>
            {capabilities.thinking ? (
              <span className={styles.headerEffort}>{effortLabel(EFFORT_STEPS[activeStep])}</span>
            ) : null}
            <IconChevronRight className={styles.headerArrow} />
          </button>

          {capabilities.thinking ? (
            <div className={styles.sliderWrap}>
              <div
                ref={trackRef}
                className={styles.sliderTrack}
                onPointerDown={(event) => {
                  event.currentTarget.setPointerCapture(event.pointerId)
                  stepFromPointerX(event.clientX)
                }}
                onPointerMove={(event) => {
                  if (event.buttons > 0) {
                    stepFromPointerX(event.clientX)
                  }
                }}
              >
                <div className={styles.sliderFill} style={{ width: effortFillPercent(activeStep) }}>
                  <span className={styles.sliderThumb} />
                </div>
                <div className={styles.sliderDots} aria-hidden="true">
                  {EFFORT_STEPS.map((step, index) => (
                    <span
                      key={step}
                      className={clsx(
                        styles.sliderDot,
                        index < activeStep && styles.sliderDotInside,
                        index === activeStep && styles.sliderDotActive
                      )}
                    />
                  ))}
                </div>
              </div>
              <div className={styles.sliderLabels} role="radiogroup" aria-label={t('thinkingDepth')}>
                {EFFORT_STEPS.map((step, index) => {
                  const selected = index === activeStep
                  return (
                    <button
                      key={step}
                      type="button"
                      role="radio"
                      aria-checked={selected}
                      className={clsx(styles.sliderStepBtn, selected && styles.sliderStepActive)}
                      onClick={() => applyStep(index)}
                    >
                      {effortLabel(step)}
                    </button>
                  )
                })}
              </div>
            </div>
          ) : null}

          <div className={styles.rowsCard}>
            <button
              type="button"
              className={styles.sheetRow}
              onClick={() => setModelPopoverOpen((value) => !value)}
            >
              <span>{t('modelLabel')}</span>
              <span className={styles.sheetRowValue}>
                <span className={styles.sheetRowValueText}>{activeConfig.model}</span>
                <IconChevronUpDown width={16} height={16} />
              </span>
            </button>
            {showSearch ? (
              <button
                type="button"
                className={styles.sheetRow}
                role="switch"
                aria-checked={search}
                onClick={() => {
                  setSearch(!search)
                  triggerNativeHaptic('selection')
                }}
              >
                <span>{t('search')}</span>
                <span className={clsx(styles.pillSwitch, search && styles.pillSwitchOn)}>
                  <span className={styles.pillKnob} />
                </span>
              </button>
            ) : null}
            <button
              type="button"
              className={styles.sheetRow}
              role="switch"
              aria-checked={autoRead}
              onClick={() => {
                setAutoRead(!autoRead)
                triggerNativeHaptic('selection')
              }}
            >
              <span>{t('autoReadLabel')}</span>
              <span className={clsx(styles.pillSwitch, autoRead && styles.pillSwitchOn)}>
                <span className={styles.pillKnob} />
              </span>
            </button>
          </div>
        </div>
      </div>
    </div>,
    document.body
  )
}
