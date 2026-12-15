# Chat Demo 物理真机测试报告（Pinky，2026-12-15）

> 设备：YukiPhone（iPhone 13，iOS 27.2.1，1170×2532，竖屏）
> 应用：Chat Demo 0.1.5（已安装 IPA；不包含本轮未提交修复）
> 方式：Pinky 真机操作 + 屏幕/无障碍树观察
> 证据：`docs/qa/screenshots/real-device-2026-12-15/`（33 张）

## 1. 结论

本轮在物理 iPhone 上完成了设置、原生顶栏、API 配置、聊天流式输出、富文本、错误恢复、搜索注入、会话管理、键盘/草稿、系统分享与文件选择器等路径的探索性回归。

真机发现 13 项问题或待改进点：

- 10 项 Web/WebView 逻辑或布局问题已在当前工作区修复，并通过 Chrome/Playwright 回归（84/84）。
- 1 项帮助文案不一致已修正。
- 2 项 `WKWebView` 原生修复（深色键盘 accessory bar、导出文件名 UUID 前缀）已完成源码修改，但本机无 Xcode，尚未编译、未生成新 IPA、未在真机复测。

**真实性边界**：模型、搜索与错误场景使用局域网 mock HTTP/SSE 服务，没有真实第三方 API Key；本报告不把 mock 结果表述为真实供应商服务测试。已安装的 0.1.5 真机包不能验证当前工作区的未提交修复，必须构建新 IPA 后复测。

## 2. 真机实测范围

| 范围 | 实际执行内容 | 结果 |
| --- | --- | --- |
| 启动与原生壳 | 冷启动进入已安装 0.1.5、原生顶栏菜单、侧栏开关、自动朗读、新对话、设置弹层显隐 | 主路径可操作；发现消息内容越过原生顶栏安全区 |
| 设置 | 根页与子页、当前模型、模型与 API、联网搜索、语音、外观、语言、字体、个性化 | 主路径通过；发现滚动头部、键盘视口、选中态与滚动恢复问题 |
| 主题与国际化 | 简体中文、英文切换；浅色、深色、跟随系统；个性化背景 | 通过；深色主聊天键盘 accessory bar 仍为浅色 |
| API 配置 | 校验错误、OpenAI 兼容模板、获取模型、测试连接、保存并激活 | mock 路径通过；发现状态提示被底部操作栏遮挡 |
| 模型能力门控 | `deepseek-v4-pro`、`deepseek-flash`、OpenAI `mock-gpt`/`mock-reasoner` | UI 门控通过；发现旧模型快照仍发送 `reasoning_effort` |
| 聊天 | 流式 reasoning/content、usage、Markdown、表格、代码块、KaTeX、500 错误与重试、停止生成、版本切换、继续生成 | mock 路径通过 |
| 搜索 | 自定义搜索端点、结果编号与网页内容注入 | mock 路径通过 |
| 输入与附件 | 键盘弹出、草稿保留、空闲态附件按钮、附件面板 | 发现空闲态按钮不可点击、面板被键盘遮挡 |
| 会话与备份 | 重命名、删除二次确认（取消）、导出分享面板、导入文件选择器（取消）、后台/前台恢复 | 面板与持久化路径通过；导出文件名出现 UUID 前缀 |
| 语音 | 系统 TTS 朗读；选择旧“系统语音”ASR 并按住说话 | TTS 路径可触发；ASR 返回“语音识别失败”，确认是占位能力 |

## 3. 真机发现与处理

| ID | 级别 | 真机现象 | 根因/修复 | 当前验证状态 |
| --- | --- | --- | --- | --- |
| RD-01 | 高 | 原生壳聊天内容顶到状态栏和原生顶栏，用户气泡被遮挡 | `SessionView.module.css` 在原生壳移动端补 `padding-top: var(--safe-top)` | Web 回归通过；待新 IPA 真机复测 |
| RD-02 | 高 | 空闲态附件“+”可见但不可点击 | `ChatInput.module.css` 给 `.compact .leading` 恢复 `pointer-events: auto` | Web 回归通过；待新 IPA 真机复测 |
| RD-03 | 高 | 键盘弹出后附件面板被遮挡 | `AttachmentSheet` portal 到 `body`；`viewport.ts` 在根元素写入 visual viewport 变量，面板绑定高度变量 | Web 回归通过；待新 IPA 真机复测 |
| RD-04 | 高 | 切到 OpenAI `mock-gpt` 后请求仍带 `reasoning_effort` | 新增 `resolveRequestCapabilities`，`createReply`、`continueReply`、`streamReply` 按当前模型能力清洗旧快照 | mock 请求体检查与单测通过；待新 IPA 真机复测 |
| RD-05 | 高 | 设置页滚动时头部透明/内容裁切 | `MobileSettingsSheet` header 增加不透明背景与层级 | Web 回归通过；待新 IPA 真机复测 |
| RD-06 | 高 | 设置/API 编辑器弹出键盘后头部滚出可视区 | `MobileSettingsSheet` 与 `Modal` overlay 绑定 visual viewport 高度/顶部偏移并约束最大高度 | Web 回归通过；待新 IPA 真机复测 |
| RD-07 | 中 | ASR 暴露“系统语音”占位选项，按住说话失败 | ASR 选项移除 system（TTS 保留）；`normalizeVoiceService` 将历史 system ASR 归一为 deepseek；同步文案 | 单测 + Web E2E 通过；待新 IPA 真机复测 |
| RD-08 | 中 | API 编辑器成功/失败状态被底部操作栏遮挡 | `Modal` 新增 `notice` 区域，`ApiSettings` 将状态移到 footer 上方固定通知区 | Web E2E 的 viewport 断言通过；待新 IPA 真机复测 |
| RD-09 | 中 | 能力开关选中态背景透明 | `.toggle.selected` 改用 `var(--ui-accent-soft)`，hover 使用 soft-strong token | Web E2E 通过；待新 IPA 真机复测 |
| RD-10 | 中 | 从设置子页返回后根页滚动位置重置 | `MobileSettingsSheet` 记录根页 `scrollTop` 并在返回时 `useLayoutEffect` 恢复 | Web E2E 通过；待新 IPA 真机复测 |
| RD-11 | 中 | 深色主聊天键盘 accessory bar 仍为白色 | `WebView.swift` theme 分支同时设置 `webView?.overrideUserInterfaceStyle` | **仅源码修改；未编译、未真机验证** |
| RD-12 | 低 | 导出分享面板显示 `UUID-文件名` | `WebView.swift` 为每次导出创建独立临时目录但保留原始文件名 | **仅源码修改；未编译、未真机验证** |
| RD-13 | 低 | 使用帮助中“通用与外观”与实际设置分组不一致 | 中英文文案改为“应用”/“App” | 文案已修正；随新 IPA 一并复测 |

### 代表性真机证据

原生壳顶部重叠：

![真机消息内容与原生顶栏重叠](screenshots/real-device-2026-12-15/chat-demo-first-chat-overlap.png)

API 配置与连接成功：

![真机 API 连接成功](screenshots/real-device-2026-12-15/chat-demo-api-connect-success.png)

ASR 占位失败证据：

![真机 ASR 占位失败](screenshots/real-device-2026-12-15/chat-demo-asr-system-failure.png)

其余证据包括：设置浅/深色、当前模型、搜索服务、个性化背景、抽屉、输入键盘/草稿、mock 获取模型、富文本、错误与重试、附件面板、浅色主聊天等，均位于同一证据目录。

## 4. 自动化与构建验证

| 检查 | 命令 | 结果 |
| --- | --- | --- |
| TypeScript | `pnpm type` | 通过 |
| Lint | `pnpm lint` | 0 warnings / 0 errors |
| 单元测试 | `pnpm test` | 16/16 通过 |
| 构建 | `pnpm build` | rspack production 通过 |
| 完整 Web E2E | `$env:PW_CHANNEL='chrome'; pnpm test:e2e` | 84/84 通过（约 4.5 分钟） |

新增回归覆盖：旧模型能力快照清洗、空闲附件按钮与 visual viewport 面板、ASR/TTS 选项与历史值归一、设置滚动恢复与键盘视口、iOS 原生壳顶部安全区、API 状态可见性、能力开关选中态。

## 5. 真机测试后状态恢复

- 当前 API/模型：恢复为 `DeepSeek`，模型 `deepseek-v4-pro`。
- 临时 `Mock Device`：已删除。
- 搜索服务：恢复为 DeepSeek 原生搜索。
- ASR/TTS：恢复为 DeepSeek 语音接口。
- 外观：恢复为跟随系统。
- 测试会话「真机测试会话」：按用户要求保留，未删除。

## 6. 仍需新 IPA 复测/未覆盖

1. 构建包含当前工作区改动的 IPA，在真机上复测 RD-01 至 RD-13，尤其是 10 项 Web 修复和 2 项 Swift 修复。
2. 真机完成导出文件实际保存/分享与导入文件实际选择，而不只验证系统面板打开/取消。
3. 完成相机、相册和文件选择的实际附件上传闭环。
4. 使用真实 DeepSeek/OpenAI 等凭据验证供应商行为；本轮没有真实第三方 API 测试。
5. 验证 DeepSeek ASR 的实际识别与系统 TTS 的音频质量；本轮只确认系统 ASR 占位失败及 TTS 路径可触发。
6. 验证强制冷启动杀进程后的持久化；本轮只完成后台/前台恢复。
7. Android 真机/模拟器不在本轮范围。
