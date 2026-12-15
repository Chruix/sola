import { useTranslate } from '../../i18n/index.js'
import { memo, useEffect, useMemo, useReducer, useState } from 'react'
import Prism from 'prismjs'
import {
  getHighlightLang,
  isHighlightLoaded,
  loadHighlight,
} from '../../services/markdown/highlight.js'
import { IconCheckOutline16, IconCopyOutline16 } from '../base/icons.js'
import { IconExpand } from '../base/referenceIcons.js'
import { Modal } from '../base/Modal.js'
import { showToast } from '../base/toastState.js'
import { copyText } from '../../utils/clipboard.js'
import { MermaidDiagram } from './MermaidDiagram.js'
import styles from './CodeBlock.module.css'

const COLLAPSE_LINE_THRESHOLD = 24

const svgSrcDoc = (svg: string) =>
  `<!doctype html><meta charset="utf-8"><style>html,body{margin:0;display:flex;align-items:center;justify-content:center;min-height:100vh;background:#fff;}svg{max-width:100%;height:auto;}</style>${svg}`

/** 代码块标题栏：左侧语言名/切换，右侧扩展/复制 */
const CodeInfoRow = ({
  code,
  infostring,
  switchMode,
  showPreview,
  onTogglePreview,
  onFullscreen,
}: {
  code: string
  infostring: string
  switchMode: 'mermaid' | 'web' | null
  showPreview: boolean
  onTogglePreview?: () => void
  onFullscreen?: () => void
}) => {
  const t = useTranslate()
  const [copied, setCopied] = useState(false)
  return (
    <div className={styles.container}>
      {switchMode && onTogglePreview ? (
        <div
          className="md-code-block-switch"
          aria-label={switchMode === 'mermaid' ? t('mermaidSwitchLabel') : t('codePreview')}
        >
          <button
            type="button"
            className={styles.button}
            aria-pressed={showPreview}
            onClick={() => !showPreview && onTogglePreview()}
          >
            {switchMode === 'mermaid' ? t('mermaidDiagram') : t('codePreview')}
          </button>
          <button
            type="button"
            className={styles.button}
            aria-pressed={!showPreview}
            onClick={() => showPreview && onTogglePreview()}
          >
            {switchMode === 'mermaid' ? t('mermaidCode') : t('codeSource')}
          </button>
        </div>
      ) : (
        <span className={styles.name}>{infostring}</span>
      )}
      <div className={styles.rightActions}>
        {onFullscreen && showPreview ? (
          <button
            type="button"
            className={styles.button}
            aria-label={t('codePreviewFullscreen')}
            onClick={onFullscreen}
          >
            <IconExpand />
          </button>
        ) : null}
        <button
          type="button"
          className={styles.button}
          onClick={async () => {
            if (!(await copyText(code))) {
              showToast({ key: 'copyFailed' })
              return
            }
            setCopied(true)
            setTimeout(() => setCopied(false), 1500)
          }}
        >
          {copied ? <IconCheckOutline16 /> : <IconCopyOutline16 />}
          <span>{t(copied ? 'copied' : 'copy')}</span>
        </button>
      </div>
    </div>
  )
}

/** 代码块：语言包按需加载；支持 Mermaid 图表、沙盒 HTML/SVG 实时预览与长代码折叠 */
export const CodeBlock = memo(function CodeBlock({
  code,
  infostring,
  loading = false,
}: {
  code: string
  infostring: string
  loading?: boolean
}) {
  const t = useTranslate()
  const lower = infostring.trim().toLowerCase()
  const isMermaid = lower === 'mermaid'
  const isHtml = lower === 'html' || lower === 'htm'
  const isSvg = lower === 'svg'
  const switchMode: 'mermaid' | 'web' | null = isMermaid ? 'mermaid' : isHtml || isSvg ? 'web' : null
  const [showPreview, setShowPreview] = useState(isMermaid)
  const [fullscreen, setFullscreen] = useState(false)
  const [expanded, setExpanded] = useState(false)
  // 语言包注册在全局 Prism 上，每次渲染直接判断；加载完成后触发一次重渲染
  const rerender = useReducer((n: number) => n + 1, 0)[1]
  const lang = getHighlightLang(infostring)
  const loaded = lang !== null && isHighlightLoaded(lang)
  useEffect(() => {
    if (lang === null || loaded) {
      return
    }
    let unmounted = false
    loadHighlight(lang).then(() => {
      if (!unmounted) {
        rerender()
      }
    })
    return () => {
      unmounted = true
    }
  }, [lang, loaded, rerender])
  const renderedHtml = useMemo(() => {
    const name = lang !== null && loaded ? lang : 'plaintext'
    return Prism.highlight(code, Prism.languages[name], name)
  }, [code, lang, loaded])
  const lineCount = useMemo(() => code.split('\n').length, [code])
  const canCollapse = !loading && !showPreview && lineCount > COLLAPSE_LINE_THRESHOLD
  const previewSrcDoc = isSvg ? svgSrcDoc(code) : code
  const sandboxPolicy = isSvg ? '' : 'allow-scripts'

  return (
    <div className="md-code-block">
      <div className="md-code-block-banner">
        <CodeInfoRow
          code={code}
          infostring={infostring}
          switchMode={switchMode}
          showPreview={showPreview}
          onTogglePreview={switchMode ? () => setShowPreview((show) => !show) : undefined}
          onFullscreen={isHtml || isSvg ? () => setFullscreen(true) : undefined}
        />
      </div>
      {isMermaid && showPreview ? (
        <MermaidDiagram code={code} loading={loading} />
      ) : (isHtml || isSvg) && showPreview ? (
        <iframe
          className={styles.previewFrame}
          sandbox={sandboxPolicy}
          referrerPolicy="no-referrer"
          srcDoc={previewSrcDoc}
          title={infostring}
        />
      ) : canCollapse && !expanded ? (
        <div className={styles.collapsedWrap}>
          <pre dangerouslySetInnerHTML={{ __html: renderedHtml }}></pre>
          <div className={styles.expandOverlay}>
            <button type="button" className={styles.button} onClick={() => setExpanded(true)}>
              {t('codeExpandAll', { lines: lineCount })}
            </button>
          </div>
        </div>
      ) : (
        <>
          <pre dangerouslySetInnerHTML={{ __html: renderedHtml }}></pre>
          {canCollapse ? (
            <div className={styles.collapseBar}>
              <button type="button" className={styles.button} onClick={() => setExpanded(false)}>
                {t('codeCollapse')}
              </button>
            </div>
          ) : null}
        </>
      )}
      {(isHtml || isSvg) && fullscreen ? (
        <Modal
          closable
          title={t('codePreviewFullscreen')}
          onClose={() => setFullscreen(false)}
        >
          <iframe
            className={styles.previewFullscreenFrame}
            sandbox={sandboxPolicy}
            referrerPolicy="no-referrer"
            srcDoc={previewSrcDoc}
            title={`${infostring} fullscreen`}
          />
        </Modal>
      ) : null}
    </div>
  )
})
