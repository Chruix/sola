# P10 — 系统提示词库与模型发现选择器（实施计划）

> 日期：2026-12-15 · 状态：已完成 （验证见 §5） · 参考：DeepSeek Harness（开源）

## 1. 目标与参考

用户要求：「参考开源项目 deepseek harness，实现自定义系统提示词，一键拉取模型，然后可以让用户勾选添加等功能。但注意，我们不是做 harness」。

**我们不是做 harness**：不引入 agent loop、工具系统、agent preset、插件体系、工作区/会话编排等 DeepSeek Harness 的框架能力；只借鉴它对个人用户可见的两个配置交互，并把它们做进 chat-demo 这个多模型 AI 客户端。

参考（本机安装的 DSH 文档，版本见 DSH 安装包）：
- `@deepseek-ai/dsh-client-ui-settings-models` 的「获取可用模型」：点击后打开可搜索选择器，不是直接写入；选择器打开时勾选已配置的模型；**更新列表**才改草稿——追加新勾选的候选、移除取消勾选的已配置模型，**回复中未列出的已配置模型保持不变**；候选使用等宽字体显示原始模型 id；若会把非空列表清空则「更新列表」禁用；「全选 / 取消全选」只改变当前可见结果。
- DSH `dsh-system-prompt` / `dsh-persona` 的提示词段与变量模板思想：提示词可按作用域组装，模板里 `{{…}}` 在渲染时解析。chat-demo 取其「可命名、可切换、可用变量」的做法，不做多段组装和插件注册。

## 2. 实施范围

### A. 系统提示词库

- 新增 `SystemPromptPreset { id, name, content, updatedAt }` 与 localStorage 存储（`chat-demo:system-prompt-presets` / `chat-demo:active-system-prompt-id`）。
- 设置 → 个性化（桌面「通用与外观」内）：默认提示词 + 自定义提示词列表，可新建、编辑、删除、点击启用；显示「使用中」徽标、内容预览。
- 新建/编辑使用弹窗：名称、内容，必填校验。删除使用中的提示词时回到默认提示词。
- 变量：`{{date}}`（YYYY-MM-DD）、`{{time}}`（HH:mm）、`{{model}}`（当前模型 id），发送请求时解析；未知变量/缺失 model 原样保留。
- 旧 `chat-demo:system-prompt` 单个文本首次读取时迁移为名为「我的提示词」的预设并启用，旧数据不丢；无预设时 `systemPrompt` 仍直接生效（兼容旧 E2E）。
- 请求路径：`store.ts` 的 `effectiveSystemPrompt()` 在发送前做变量解析；非 deepseek 协议也照常发送 system。

### B. 模型发现（一键拉取 + 勾选添加）

- API 编辑器「获取模型」：仍然一次 GET /models（`fetchApiModels`），成功后改为打开「选择模型」弹窗，不直接改 models 输入框。
- 弹窗：搜索框（按模型 id 不区分大小写包含匹配）、复选框列表（等宽字体显示原始 id）、已选/总数、全选/取消全选（只作用于当前筛选结果）、取消、更新列表。
- 选择器打开时勾选已配置模型；原模型列表为空时默认全选候选；重复候选去重；已配置但回复未列出的模型保留；若合并后会空列表，更新按钮禁用并提示至少保留一个。
- 点「更新列表」才写回 models 输入框（并清空状态为「模型列表已更新」）；取消不改草稿；顶部「获取模型」的加载/错误状态保留。
- 纯函数 `mergeModelSelection(configured, candidates, checked)` 单测覆盖合并语义。

## 3. 非目标

- 不实现 DSH 的 agent preset、工具、插件、会话编排、工作区等 harness 能力。
- 不改变 API 配置格式的语义（仍为 name/protocol/origin/apiKey/models/model）；不新增云端存储。
- 不引入新依赖。

## 4. 验收标准

1. `pnpm type`、`pnpm lint`（0 warnings/0 errors）、`pnpm test`、`pnpm build` 全部通过。
2. 单测覆盖：`resolveSystemPrompt` 的 date/time/model/未知变量；`normalizeSystemPromptPresets` 清理；`mergeModelSelection` 的增删保留与去重。
3. Playwright 新增 P10 用例（3 projects）：系统提示词新建→发送请求实际 system content 已替换变量→刷新后仍在→删除回默认；模型弹窗 已配置预勾选→搜索过滤→勾选 mock-reasoner→更新列表→再取模型二者勾选→取消 mock-gpt→models 变 mock-reasoner→保存 localStorage。
4. 全量 Playwright 无回归（原 99 条 + 新 6 条 = 105 条，按实际运行结果记录）。
5. 文档同步：docs/PROGRESS.md、docs/ARCHITECTURE.md、TESTING.md、CHANGELOG.md 记录本次实际验证；未验证边界如实标注（本机 Windows 无 Xcode）。

## 5. 实际结果（2026-12-15）

- `pnpm type` 通过；`pnpm lint` 0 warnings/0 errors（158 files）；`pnpm test` **19/19**（原 16 + 新 3）；`pnpm build` 通过。
- `tests/e2e/p10-prompt-model.spec.ts` **6/6 passed**（2 用例×3 projects，21.5s）。
- 全量 Playwright **105 tests**：第一次 103 passed / 2 failed（Windows 截图 UNKNOWN 落盘错误，非断言）；单跑 `ui-audit.spec.ts -g 'desktop core pages' --project=mobile-light --project=mobile-dark` 4/4 passed。
- 未验证：本机无 Xcode / iOS Simulator / Android Emulator；仅 Chrome/Playwright WebView 证据。
