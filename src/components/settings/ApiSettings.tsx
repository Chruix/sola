import clsx from 'clsx'
import { useState } from 'react'
import { useTranslate } from '../../i18n/index.js'
import { ApiError, fetchApiModels, verifyApiKey } from '../../services/api/client.js'
import {
  API_PROTOCOLS,
  type ApiProtocol,
} from '../../services/api/protocols.js'
import { API_PROVIDER_PRESETS } from '../../services/api/providers.js'
import { classifyApiError } from '../../services/api/errors.js'
import {
  addApiConfig,
  DEFAULT_API_MODELS,
  DEFAULT_API_ORIGIN,
  deleteApiConfig,
  parseApiOrigin,
  setActiveApi,
  updateApiConfig,
  useSettings,
  type ApiConfig,
} from '../../services/settings.js'
import { Button } from '../base/Button.js'
import { IconCheckOutline16, IconEditOutline16, IconTrashOutline16 } from '../base/icons.js'
import { IconButton } from '../base/IconButton.js'
import { IconPlus } from '../base/referenceIcons.js'
import { Modal } from '../base/Modal.js'
import { showToast } from '../base/toastState.js'
import styles from './Settings.module.css'

const DEFAULT_MODELS = DEFAULT_API_MODELS.join(', ')

/** 协议选择器上的名称与说明（i18n key） */
const PROTOCOL_LABEL: Record<ApiProtocol, 'apiConfigProtocolDeepseek' | 'apiConfigProtocolOpenai' | 'apiConfigProtocolAnthropic' | 'apiConfigProtocolGoogle'> = {
  deepseek: 'apiConfigProtocolDeepseek',
  openai: 'apiConfigProtocolOpenai',
  anthropic: 'apiConfigProtocolAnthropic',
  google: 'apiConfigProtocolGoogle',
}
const PROTOCOL_HINT: Record<ApiProtocol, 'apiConfigProtocolHintDeepseek' | 'apiConfigProtocolHintOpenai' | 'apiConfigProtocolHintAnthropic' | 'apiConfigProtocolHintGoogle'> = {
  deepseek: 'apiConfigProtocolHintDeepseek',
  openai: 'apiConfigProtocolHintOpenai',
  anthropic: 'apiConfigProtocolHintAnthropic',
  google: 'apiConfigProtocolHintGoogle',
}

/** 模型列表允许用中英文逗号或换行分隔 */
const parseModels = (value: string): string[] => [
  ...new Set(
    value
      .split(/[,，\n]/)
      .map((model) => model.trim())
      .filter(Boolean)
  ),
]

/**
 * API 管理：保存多套地址与 Key，点击卡片切换当前使用的 API。
 * 每套配置可包含多个模型，输入框上方的模型按钮负责切换。
 */
export const ApiSettings = () => {
  const t = useTranslate()
  const configs = useSettings((state) => state.apiConfigs)
  const activeApiId = useSettings((state) => state.activeApiId)
  // 当前配置还没有 Key 时直接打开编辑，首次进入设置即可完成配置
  const [editing, setEditing] = useState<ApiConfig | 'new' | null>(() => {
    const config = configs.find((item) => item.id === activeApiId) ?? configs[0]
    return config && !config.apiKey ? config : null
  })
  const [deleting, setDeleting] = useState<ApiConfig | null>(null)

  return (
    <div className={styles.apiSettings}>
      <div className={styles.apiList}>
        {configs.map((config) => {
          const active = config.id === activeApiId
          return (
            <div
              key={config.id}
              className={clsx(styles.apiItem, active && styles.apiItemActive)}
            >
              <button
                type="button"
                className={styles.apiSelect}
                aria-pressed={active}
                onClick={() => {
                  setActiveApi(config.id)
                  if (!config.apiKey) {
                    setEditing(config)
                  }
                }}
              >
                <span className={styles.apiNameRow}>
                  <span className={styles.apiName}>{config.name}</span>
                  {active ? (
                    <span className={styles.apiBadge}>{t('apiConfigActive')}</span>
                  ) : null}
                  {config.apiKey || config.protocol === 'openai' ? null : (
                    <span className={styles.apiKeyMissing}>{t('apiConfigKeyMissing')}</span>
                  )}
                </span>
                <span className={styles.apiMeta}>{config.origin}</span>
                <span className={styles.apiMeta}>
                  {t('apiConfigModels')}: {config.models.join(' · ')}
                </span>
              </button>
              <span className={styles.apiActions}>
                <IconButton
                  icon={<IconEditOutline16 />}
                  tooltip={t('apiConfigEdit')}
                  onClick={() => setEditing(config)}
                />
                <IconButton
                  icon={<IconTrashOutline16 />}
                  tooltip={t('delete')}
                  disabled={configs.length <= 1}
                  onClick={() => setDeleting(config)}
                />
              </span>
            </div>
          )
        })}
      </div>
      <Button
        block
        variant="outlined"
        size="m"
        className={styles.apiAdd}
        onClick={() => setEditing('new')}
      >
        <IconPlus />
        {t('apiConfigAdd')}
      </Button>
      {editing ? (
        <ApiConfigEditor
          config={editing === 'new' ? null : editing}
          onClose={() => setEditing(null)}
        />
      ) : null}
      {deleting ? (
        <DeleteApiConfirm config={deleting} onClose={() => setDeleting(null)} />
      ) : null}
    </div>
  )
}

type Status = { kind: 'success' | 'error'; text: string } | null

/** 添加或编辑一套 API；测试连接不阻塞保存，兼容不实现 GET /models 的自定义服务 */
const ApiConfigEditor = ({
  config,
  onClose,
}: {
  config: ApiConfig | null
  onClose: () => void
}) => {
  const t = useTranslate()
  const [name, setName] = useState(config?.name ?? '')
  const [protocol, setProtocol] = useState<ApiProtocol>(config?.protocol ?? 'deepseek')
  const [origin, setOrigin] = useState(config?.origin ?? DEFAULT_API_ORIGIN)
  const [apiKey, setApiKey] = useState(config?.apiKey ?? '')
  const [models, setModels] = useState(
    config ? config.models.join(', ') : DEFAULT_MODELS
  )
  const [testing, setTesting] = useState(false)
  const [status, setStatus] = useState<Status>(null)
  /** 从 GET /models 获取的可用模型；为 null 时尚未获取 */
  const [available, setAvailable] = useState<string[] | null>(null)
  const [fetching, setFetching] = useState(false)
  const selectedModels = parseModels(models)

  const validate = (): string | null => {
    if (!name.trim()) {
      return t('apiConfigNameRequired')
    }
    if (!parseApiOrigin(origin).ok) {
      return t('apiConfigOriginInvalid')
    }
    if (!apiKey.trim() && protocol !== 'openai') {
      return t('apiConfigKeyRequired')
    }
    if (parseModels(models).length === 0) {
      return t('apiConfigModelsRequired')
    }
    return null
  }

  const describeError = (cause: unknown): string => {
    if (classifyApiError(cause) === 'unauthorized') {
      return t('apiKeyInvalid')
    }
    if (cause instanceof ApiError && cause.localMessage) {
      return t(cause.localMessage.key, cause.localMessage.params)
    }
    return cause instanceof Error ? cause.message : String(cause)
  }

  const test = async () => {
    const error = validate()
    if (error) {
      setStatus({ kind: 'error', text: error })
      return
    }
    const parsed = parseApiOrigin(origin)
    setTesting(true)
    setStatus(null)
    try {
      await verifyApiKey(
        apiKey.trim(),
        undefined,
        parsed.ok ? (parsed.origin ?? DEFAULT_API_ORIGIN) : DEFAULT_API_ORIGIN,
        protocol
      )
      setStatus({ kind: 'success', text: t('apiConfigTestSuccess') })
    } catch (cause) {
      setStatus({
        kind: 'error',
        text: t('apiConfigTestFailed', { message: describeError(cause) }),
      })
    } finally {
      setTesting(false)
    }
  }

  const fetchModels = async () => {
    const parsed = parseApiOrigin(origin)
    if (!parsed.ok) {
      setStatus({ kind: 'error', text: t('apiConfigOriginInvalid') })
      return
    }
    if (!apiKey.trim()) {
      if (protocol !== 'openai') {
        setStatus({ kind: 'error', text: t('apiConfigKeyRequired') })
        return
      }
    }
    setFetching(true)
    setStatus(null)
    try {
      const list = await fetchApiModels(
        apiKey.trim(),
        undefined,
        parsed.origin ?? DEFAULT_API_ORIGIN,
        protocol
      )
      setAvailable(list)
      setStatus({
        kind: 'success',
        text: t('apiConfigModelsFetched', { count: list.length }),
      })
    } catch (cause) {
      setAvailable(null)
      setStatus({
        kind: 'error',
        text: t('apiConfigModelsFetchFailed', { message: describeError(cause) }),
      })
    } finally {
      setFetching(false)
    }
  }

  const toggleModel = (model: string) => {
    const next = selectedModels.includes(model)
      ? selectedModels.filter((item) => item !== model)
      : [...selectedModels, model]
    setModels(next.join(', '))
    setStatus(null)
  }

  const save = () => {
    const error = validate()
    if (error) {
      setStatus({ kind: 'error', text: error })
      return
    }
    const parsed = parseApiOrigin(origin)
    if (!parsed.ok) {
      return
    }
    const modelList = parseModels(models)
    const input = {
      name: name.trim(),
      protocol,
      origin: parsed.origin ?? DEFAULT_API_ORIGIN,
      apiKey: apiKey.trim(),
      models: modelList,
      // 编辑时保留原来的模型选择；被移除时回退到第一个
      model: config && modelList.includes(config.model) ? config.model : modelList[0],
    }
    if (config) {
      updateApiConfig(config.id, input)
      showToast({ key: 'apiConfigUpdated' })
    } else {
      const created = addApiConfig(input)
      // 新添加的 API 直接切换为当前使用
      setActiveApi(created.id)
      showToast({ key: 'apiConfigAdded' })
    }
    onClose()
  }

  return (
    <Modal
      title={t(config ? 'apiConfigEditTitle' : 'apiConfigAddTitle')}
      closable
      className={styles.apiEditor}
      overlayClassName={styles.nestedOverlay}
      onClose={onClose}
      notice={
        status ? (
          <div
            className={clsx(
              status.kind === 'success' && styles.apiTestSuccess,
              status.kind === 'error' && styles.error
            )}
            role="status"
            aria-live="polite"
          >
            {status.text}
          </div>
        ) : null
      }
      footer={
        <>
          <Button variant="outlined" size="m" onClick={onClose}>
            {t('cancel')}
          </Button>
          <Button
            variant="outlined"
            size="m"
            disabled={testing || fetching}
            onClick={() => void test()}
          >
            {t(testing ? 'apiConfigTesting' : 'apiConfigTest')}
          </Button>
          <Button size="m" onClick={save}>
            {t('confirm')}
          </Button>
        </>
      }
    >
      <div className={styles.apiForm}>
        <div className={styles.apiField}>
          <span className={styles.apiFieldLabel}>{t('apiConfigPreset')}</span>
          <div className={styles.apiPresets}>
            {API_PROVIDER_PRESETS.map((preset) => (
              <button
                key={preset.id}
                type="button"
                className={styles.apiPresetChip}
                onClick={() => {
                  setName(preset.name)
                  setProtocol(preset.protocol)
                  setOrigin(preset.origin)
                  setModels(preset.models.join(', '))
                  setAvailable(null)
                  setStatus(null)
                }}
              >
                {preset.name}
              </button>
            ))}
          </div>
          <span className={styles.apiFieldHint}>{t('apiConfigPresetHint')}</span>
        </div>
        <label className={styles.apiField}>
          <span className={styles.apiFieldLabel}>{t('apiConfigProtocol')}</span>
          <select
            className={styles.apiFieldInput}
            value={protocol}
            onChange={(event) => {
              setProtocol(event.target.value as ApiProtocol)
              setStatus(null)
            }}
          >
            {API_PROTOCOLS.map((value) => (
              <option key={value} value={value}>
                {t(PROTOCOL_LABEL[value])}
              </option>
            ))}
          </select>
          <span className={styles.apiFieldHint}>{t(PROTOCOL_HINT[protocol])}</span>
        </label>
        <label className={styles.apiField}>
          <span className={styles.apiFieldLabel}>{t('apiConfigName')}</span>
          <input
            className={styles.apiFieldInput}
            placeholder={t('apiConfigNamePlaceholder')}
            autoComplete="off"
            spellCheck={false}
            value={name}
            onChange={(event) => {
              setName(event.target.value)
              setStatus(null)
            }}
          />
        </label>
        <label className={styles.apiField}>
          <span className={styles.apiFieldLabel}>{t('apiConfigOrigin')}</span>
          <input
            className={styles.apiFieldInput}
            inputMode="url"
            placeholder={DEFAULT_API_ORIGIN}
            autoComplete="off"
            spellCheck={false}
            value={origin}
            onChange={(event) => {
              setOrigin(event.target.value)
              setAvailable(null)
              setStatus(null)
            }}
          />
        </label>
        <label className={styles.apiField}>
          <span className={styles.apiFieldLabel}>{t('apiConfigKey')}</span>
          <input
            className={styles.apiFieldInput}
            type="password"
            placeholder={t('apiConfigKeyPlaceholder')}
            autoComplete="off"
            spellCheck={false}
            value={apiKey}
            onChange={(event) => {
              setApiKey(event.target.value)
              setAvailable(null)
              setStatus(null)
            }}
          />
          {protocol === 'openai' ? (
            <span className={styles.apiFieldHint}>{t('apiConfigKeyOptional')}</span>
          ) : null}
        </label>
        <div className={styles.apiField}>
          <div className={styles.apiFieldHeader}>
            <span className={styles.apiFieldLabel}>{t('apiConfigModels')}</span>
            <button
              type="button"
              className={styles.apiFetchModels}
              disabled={fetching || testing}
              onClick={() => void fetchModels()}
            >
              {t(fetching ? 'apiConfigModelsFetching' : 'apiConfigModelsFetch')}
            </button>
          </div>
          <input
            className={styles.apiFieldInput}
            aria-label={t('apiConfigModels')}
            placeholder={DEFAULT_MODELS}
            autoComplete="off"
            spellCheck={false}
            value={models}
            onChange={(event) => {
              setModels(event.target.value)
              setAvailable(null)
              setStatus(null)
            }}
          />
          <span className={styles.apiFieldHint}>{t('apiConfigModelsHint')}</span>
          {available ? (
            <div className={styles.apiModelChips}>
              {available.map((model) => {
                const selected = selectedModels.includes(model)
                return (
                  <button
                    key={model}
                    type="button"
                    className={clsx(
                      styles.apiModelChip,
                      selected && styles.apiModelChipSelected
                    )}
                    aria-pressed={selected}
                    onClick={() => toggleModel(model)}
                  >
                    {selected ? <IconCheckOutline16 /> : null}
                    <span className={styles.apiModelChipText}>{model}</span>
                  </button>
                )
              })}
            </div>
          ) : null}
        </div>
      </div>
    </Modal>
  )
}

const DeleteApiConfirm = ({ config, onClose }: { config: ApiConfig; onClose: () => void }) => {
  const t = useTranslate()
  return (
    <Modal
      title={t('apiConfigDeleteTitle')}
      overlayClassName={styles.nestedOverlay}
      onClose={onClose}
      footer={
        <>
          <Button variant="outlined" size="m" autoFocus onClick={onClose}>
            {t('cancel')}
          </Button>
          <Button
            variant="danger"
            size="m"
            onClick={() => {
              deleteApiConfig(config.id)
              showToast({ key: 'apiConfigDeleted' })
              onClose()
            }}
          >
            {t('delete')}
          </Button>
        </>
      }
    >
      {t('apiConfigDeleteDescription', { name: config.name })}
    </Modal>
  )
}
