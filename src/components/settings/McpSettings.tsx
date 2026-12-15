import { useState } from 'react'
import { useTranslate } from '../../i18n/index.js'
import { setMcpService, useSettings } from '../../services/settings.js'
import { listMcpTools, type McpTool } from '../../services/tools/mcpClient.js'
import { showToast } from '../base/toastState.js'
import styles from './PersonalSettings.module.css'

/** 可选轻量 HTTP MCP 远程工具：默认关闭并在关闭时从聊天界面完全隐藏。 */
export const McpSettings = () => {
  const t = useTranslate()
  const mcp = useSettings((state) => state.mcpService)
  const [busy, setBusy] = useState(false)
  const [tools, setTools] = useState<McpTool[]>([])

  const fetchTools = async () => {
    setBusy(true)
    try {
      const list = await listMcpTools(mcp.endpoint, mcp.apiKey)
      setTools(list)
      showToast({ key: 'mcpToolsCount', params: { count: list.length } })
    } catch {
      showToast({ key: 'mcpFetchFail', type: 'error' })
    } finally {
      setBusy(false)
    }
  }

  return (
    <div className={styles.serviceSection}>
      <span className={styles.groupLabel}>{t('mcpTitle')}</span>
      <div className={styles.serviceCard}>
        <div className={styles.serviceRow}>
          <span className={styles.serviceLabel}>{t('mcpEnable')}</span>
          <button
            type="button"
            className={styles.chip + (mcp.enabled ? ' ' + styles.chipSelected : '')}
            aria-pressed={mcp.enabled}
            onClick={() => setMcpService({ enabled: !mcp.enabled })}
          >
            {mcp.enabled ? t('settingsBiometricOn') : t('settingsBiometricOff')}
          </button>
        </div>
        {mcp.enabled ? (
          <>
            <div className={styles.serviceRow}>
              <span className={styles.serviceLabel}>{t('mcpEndpoint')}</span>
              <input
                className={styles.compactInput}
                aria-label={t('mcpEndpoint')}
                value={mcp.endpoint}
                placeholder="https://mcp.example.com/rpc"
                onChange={(e) => setMcpService({ endpoint: e.target.value })}
              />
            </div>
            <div className={styles.serviceRow}>
              <span className={styles.serviceLabel}>{t('mcpKey')}</span>
              <input
                type="password"
                className={styles.compactInput}
                aria-label={t('mcpKey')}
                value={mcp.apiKey}
                onChange={(e) => setMcpService({ apiKey: e.target.value })}
              />
            </div>
            <div className={styles.actions}>
              <button
                type="button"
                className={styles.chip}
                disabled={busy || !mcp.endpoint.trim()}
                onClick={() => void fetchTools()}
              >
                {t('mcpFetchTools')}
              </button>
              {tools.length > 0 ? (
                <span className={styles.cardHint}>
                  {tools.map((tool) => tool.name).join(' · ')}
                </span>
              ) : null}
            </div>
          </>
        ) : null}
      </div>
    </div>
  )
}
