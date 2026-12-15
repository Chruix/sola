# Chat Demo 工程质量审查与移动端测试报告（2026-12-15）

> UI/UX 专项重构的 WebView 验收、问题修复记录与截图索引见 `docs/qa/UI_REFACTOR_REPORT.md`；2026-12-15 Pinky 物理真机测试见 `docs/qa/REAL_DEVICE_TEST_REPORT_2026-12-15.md`；本文保留工程质量审查与 v0.1.5 原生回归记录，历史 CI 结果不代表当前未提交源码。

## 1. 范围与结论

对 0.1.4 多模型版本做质量审查、移动端兼容性验证和问题修复；不新增产品功能、不做大规模改版。
本轮修复了 3 个深色模式阻断问题、2 个主题启动/原生栏同步问题，并完成独立第三方产品的去品牌化整改。

**验证口径**：本轮没有真实模型 API 凭据，未做“真实 API 测试”；OpenAI Compatible 协议使用本地 mock HTTP 服务实测（真实浏览器/真实网络栈、模拟 SSE），Web UI 用 Playwright + Chrome 实测，移动端通过 GitHub Actions 的模拟器运行（见 §5）。物理真机未执行（本环境无设备）。不得把这里任何结果表述为物理真机结论。

## 2. 静态审查 / 功能审查发现与修复

| ID | 级别 | 问题 | 修复 |
| --- | --- | --- | --- |
| QA-01 | 高 | 深色模式下移动端侧边栏整块仍为 #fff，浅色文字几乎不可读（Sider mobile 样式无暗色覆盖） | 硬编码浅色改为 --dsw-alias-* / --dsw-specific-* 语义变量；after 截图验证 |
| QA-02 | 高 | 对话搜索页全屏背景/文字/输入框硬编码浅色，深色模式白整屏 | ConversationSearch.module.css 全面改语义变量 |
| QA-03 | 高 | 附件面板 sheet/选项硬编码 #f8f8f8/#fff，深色模式白底 | AttachmentSheet.module.css 改语义变量（缩略图插画色保留） |
| QA-04 | 中 | 深色主题首帧先白后黑（theme 在 JS 加载后才设置） | index.html 头部加同步 theme-boot 脚本：读 localStorage + prefers-color-scheme，提前设 color-scheme/html background/meta theme-color |
| QA-05 | 中 | 应用内切深/浅色后原生状态栏/导航栏及 iOS UIUserInterfaceStyle 不跟随 | theme.ts 调 window.chatDemoTheme.setTheme / webkit appBridge theme；Android WindowCompat 图标；iOS window.overrideUserInterfaceStyle |
| QA-06 | 高 | 大量 DeepSeek 官方品牌/官方链接/备案号/账号文案残留（违反独立第三方定位） | 见 §3 |
| QA-07 | 中 | 未填系统提示词时强制发送“该助手为DeepSeek，由深度求索公司创造。”品牌身份 | 改为中性 Chat Demo 默认提示词，所有协议一致；自定义优先 |
| QA-08 | 中 | 余额不足提示链 platform.deepseek.com/top_up；导出名 deepseek_data-…；占位“DeepSeek 官方” | 删除官方充值外链；改 chat-demo-history-日期.zip；改“我的模型服务” |

其它保留：deepseek 作为供应商/协议名、deepseek-flash 等模型 ID 是实际供应商配置，不属于品牌冒充；MIT LICENSE 与版权声明保留。

## 3. 去品牌化清单（按新要求）

- 应用名 appName: DeepSeek → Chat Demo；index.html title → Chat Demo · 多模型 AI 客户端 + 中性 description。
- 删 WhaleLogo / DeepSeekWordmark 及引用；欢迎页改品牌行；iOS AppIcon 替换为自制 CD 气泡图标；Android 新增 mipmap 图标并 manifest 引用。
- iOS CFBundleDisplayName / pbxproj → Chat Demo；Android strings app_name → Chat Demo；MainActivity 注释改。
- 删：浙ICP备案号、deepseek.com 服务协议/帮助外链、deepseek-ai/chat-demo 帮助外链、退出登录/账号管理文案/本地版本无需登录。
- 检查更新打开本项目 Releases 页 https://github.com/Chruix/chat-demo-ios/releases ；显示 meta application-version。
- 新增应用内文档：服务协议/隐私说明/使用帮助/开源许可（桌面 Settings→关于 AboutSettings；移动端 terms/privacy/help 页），按实际本地优先无账号写。
- 设置 IA：桌面侧栏顺序 模型与 API → 通用与外观 → 数据管理 → 关于；移动端第一组“模型与 API”，文档内页。
- 默认系统提示词改“你是 Chat Demo，一个乐于助人的 AI 助手。”；backup 文件名 chat-demo-history-YYYYMMDD.zip。

## 4. 自动化测试资产

- playwright.config.ts：3 projects（desktop-light 1280x800、mobile-light 390x844 dpr3、mobile-dark 390x844 dpr3）+ 内置静态 server + mock OpenAI server。
- tests/e2e/app.spec.ts：6 用例×3=18；首次启动/DeepSeek原生能力保留/OpenAI兼容门控流式/系统提示词/HTTP错误/主题持久化/移动无overflow。
- tests/e2e/visual.spec.ts：2×3=6 张深浅 welcome 截图 → docs/qa/screenshots。
- 单测 src/services/api/__tests__/adapters.test.ts 6/6。
- workflows: web-e2e.yml, ios-simulator-matrix.yml, android-emulator-test.yml（原有 build-ios-ipa/build-android-apk 保留）。
- 截图证据：docs/qa/screenshots/（welcome-*、before-mobile-dark-sider、after-mobile-dark-sider/search/attachment）。

## 5. 本轮实际执行结果

| 检查 | 工具 | 结果 |
| --- | --- | --- |
| TypeScript | pnpm type | exit 0 |
| Lint | pnpm lint | 0 errors 0 warnings |
| 单元测试 | pnpm test | 6/6 pass |
| Web E2E | PW_CHANNEL=chrome pnpm test:e2e (Windows Chrome) | 24/24 pass (24.6s) |
| 构建 | pnpm build | rspack success |
| CI Web E2E | GitHub Actions Web E2E Tests #49343122118 | success（24/24） |
| iOS simulator matrix | GitHub Actions iOS Simulator Matrix #49343121984 | success；6 张截图+日志 |
| Android emulator | GitHub Actions Android Emulator Test #49343121970 | 本轮结束时 in_progress，未确认通过（见限制） |

## 6. 设备适配矩阵（实测）

| 平台 | 设备/分辨率 | 主题 | 验证 |
| --- | --- | --- | --- |
| Web | Desktop 1280×800 Chrome | light | 24/24 pass；welcome 截图 |
| Web | 390×844 dpr3 Chrome（iPhone 13 同尺寸） | light | 24/24 pass；截图 |
| Web | 390×844 dpr3 Chrome | dark | 24/24 pass；截图 |
| iOS Simulator | iPhone 16 Pro / iPhone 16 / iPhone SE 3rd × light/dark | light/dark | 通过；6 张截图（build/ios-matrix + docs/qa/screenshots/ios-*.png） |
| Android Emulator | Pixel 6 API 35 | light/dark | 工作流 #49343121970 in_progress 未完成 |

**未覆盖/限制**：无物理真机；无真实 API Key（仅 mock OpenAI）；未测真实设备键盘动画、系统权限弹窗、GPU 帧率；未做 a11y 读屏器与性能 profiling。待补项在完成前不宣称通过。iOS Simulator Matrix #49343121984 成功：3 台设备 × 2 主题均截屏并保存日志；Android Emulator #49343121970 在报告时仍 in_progress（未确认通过，不能当作成功证据）。

## 7. 2026-12-15 v0.1.5 用户真机反馈回归

- 反馈：截图仍是旧 HTML 顶栏（无原生 Liquid Glass）、字体漂移、过渡动画缺失；DeepSeek v4-pro 发送消息报 server-side tool calls/title generation unavailable。
- 根因确认：GitHub 最新 Release 仍指向旧 v0.1.4-mobile.2 安装包；原生顶栏等 React nativeReady 后才出现；未做触摸级自动化；侧边栏打开时原生标题与搜索框重叠；从抽屉打开设置后关闭，抽屉状态未关闭；请求层对 v4-pro 无条件发送 DeepSeek tools/title。
- 修复：见 CHANGELOG 0.1.5、docs/IOS_NATIVE.md；新增 XCUITest 目标与 ios-native-ui-tests.yml（真实点击，非仅启动截图）。
- 验证：Playwright 39/39（含 v4-pro mock SSE）；XCUITest #49456594740 light/dark 均通过；Build iOS IPA #49456594862 success；Web E2E #49456594789 success；截图 docs/qa/screenshots/ios26-uitest/。
- 限制：模拟器验证仍非物理真机；真实 DeepSeek API 未测，只复现了服务端文案对应的请求形态；旧 iOS<26 未运行。

## 8. 2026-12-15 Pinky 物理真机测试

### 8.1 范围与结论

- 设备：YukiPhone（iPhone 13，iOS 27.2.1，1170×2532，竖屏）；应用：已安装 Chat Demo 0.1.5。
- 方法：Pinky 真机操作与屏幕/无障碍树观察；模型、搜索和错误场景使用局域网 mock HTTP/SSE，无真实第三方 API Key。
- 结论：完成设置、模型/API、主题与国际化、原生顶栏/抽屉、流式聊天、富文本、错误重试、搜索注入、键盘/草稿、附件面板、会话管理、系统面板、后台/前台恢复等探索性回归。真机发现 13 项问题；当前工作区已修复 10 项 Web/WebView 问题与 1 项文案，2 项 Swift 修复未编译、未真机验证。
- 证据：`docs/qa/screenshots/real-device-2026-12-15/`（33 张）；逐项根因、修复和边界见 `docs/qa/REAL_DEVICE_TEST_REPORT_2026-12-15.md`。

### 8.2 真机确认的关键问题

| 编号 | 问题 | 当前处理 | 验证状态 |
| --- | --- | --- | --- |
| RD-01 | 原生壳消息内容压状态栏/原生顶栏 | `SessionView` 原生壳补顶部安全区 | Web 回归通过；待新 IPA 真机复测 |
| RD-02 | 空闲态附件“+”不可点击 | 恢复 `.compact .leading` 的指针事件 | Web 回归通过；待新 IPA 真机复测 |
| RD-03 | 键盘遮挡附件面板 | portal 到 body + visual viewport 变量绑定 | Web 回归通过；待新 IPA 真机复测 |
| RD-04 | 旧模型快照仍向 OpenAI mock 发送 `reasoning_effort` | 新增请求能力清洗并覆盖 create/continue/stream | mock 请求检查 + 单测通过；待新 IPA 真机复测 |
| RD-05 | 设置滚动头部透明/裁切 | header 不透明背景与 z-index | Web 回归通过；待新 IPA 真机复测 |
| RD-06 | 设置/API 编辑器键盘弹出后头部滚出视口 | overlay 绑定 visual viewport 高度与偏移 | Web 回归通过；待新 IPA 真机复测 |
| RD-07 | ASR 暴露 system 占位并失败 | 移除 ASR system 选项，历史值归一为 deepseek，TTS 保留 system | 单测 + Web E2E 通过；待新 IPA 真机复测 |
| RD-08 | API 状态被 footer 遮挡 | Modal 增加 footer 上方 notice 区域 | Web E2E viewport 断言通过；待新 IPA 真机复测 |
| RD-09 | 能力开关选中态透明 | 使用 accent soft token | Web E2E 通过；待新 IPA 真机复测 |
| RD-10 | 设置子页返回后根页滚动位置重置 | 记录并恢复 root scrollTop | Web E2E 通过；待新 IPA 真机复测 |
| RD-11 | 深色主聊天键盘 accessory bar 为白色 | `WebView.swift` 增加 `webView?.overrideUserInterfaceStyle` | **仅源码修改；未编译、未真机验证** |
| RD-12 | 导出分享面板文件名带 UUID 前缀 | `WebView.swift` 使用独立临时目录并保留原始文件名 | **仅源码修改；未编译、未真机验证** |
| RD-13 | 使用帮助“通用与外观”文案不一致 | 中英文改为“应用”/“App” | 已修正；随新 IPA 复测 |

### 8.3 当前验证与未覆盖

| 检查 | 结果 |
| --- | --- |
| `pnpm type` | 通过 |
| `pnpm lint` | 0 warnings / 0 errors |
| `pnpm test` | 16/16 通过 |
| `pnpm build` | 通过 |
| `PW_CHANNEL=chrome pnpm test:e2e` | 84/84 通过（约 4.5 分钟） |

- 已安装的 0.1.5 真机包不包含当前工作区修复；上述 Web 修复不能标为“真机复测通过”。
- 导出/导入只验证系统面板打开/取消，未完成实际保存/选择闭环；附件面板未验证实际相机/相册/文件上传；DeepSeek ASR 未做成功识别；未做强制冷启动；Android 未在本轮覆盖。
- 测试后配置已恢复：DeepSeek API/`deepseek-v4-pro`、DeepSeek 原生搜索、DeepSeek ASR/TTS、跟随系统外观；临时 Mock Device 已删除；「真机测试会话」按用户要求保留。

## 9. 2026-12-15 chatgpt-ios-ui UI 直接移植验收

- 范围：克隆参考仓库（`dc6e6a52b14a67051f6534cc674cc32ddd9cb9d1`）后，把主聊天、欢迎页、悬浮顶栏/分段胶囊、输入区/附件气泡/思考仪表、抽屉推入与设置全屏分组组件级翻译到 React WebView；详细映射见 `docs/qa/UI_DIRECT_PORT_PLAN.md`。
- 静态与单测：`pnpm type` 通过；`pnpm lint` 0 warnings/0 errors；`pnpm test` 16/16；`pnpm build` 通过。
- 浏览器 E2E：`PW_CHANNEL=chrome pnpm test:e2e` **99/99 通过**（84 既有 + 15 新交互动画回归，desktop-light / mobile-light / mobile-dark）。
- 视觉证据：`docs/qa/screenshots/ui-refactor/direct-port-final/` 70 张；已人工检查移动浅/深色空白态、附件气泡、设置、对话、抽屉、键盘代理与桌面页面。
- 未验证：本机无 Xcode / iOS Simulator / Android Emulator；iOS 原生顶栏仍为上一轮未编译源码且不含空白态变体；当前 WebView 改动未装入新 IPA；真实第三方 API 未测（E2E 为本地 mock HTTP/SSE）。

## 10. 2026-12-15 用户反馈修复（动画与交互）

- 根因一：`App.module.css` 的组合媒体查询前缀否定优先级错误使 reduced-motion 的 `transition:none` 在全部移动端命中，抽屉推入无动画。已改基础 `.main` transition + 独立 reduced-motion 覆盖；恢复 380ms 推入/回退。
- 根因二：`ChatInput` textarea 失焦立刻 `setComposerFocused(false)` 使空草稿会话展开态先塌缩，点 +、麦克风、思考/搜索、主按钮首次点击被吞；改 140ms 延迟 + activeElement 判定。
- 补齐 Modal/Menu/settings overlay/settings page 动画；修外观行错误 chevron、语音按钮可访问名重复、原生顶栏隐藏的 46px 安全区残留。新增 `interaction-regression.spec.ts` 5×3；最终 Playwright **99/99**；全部静态检查通过。
