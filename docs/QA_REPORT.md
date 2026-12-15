# Chat Demo 工程质量审查与移动端测试报告（2026-12-15）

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
