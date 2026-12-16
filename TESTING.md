# TESTING

> 最近更新：2026-12-16（Sola `0.2.0 build 12` `Chruix/sola` `512c092` 5/5 CI 全绿；本地静态与 31/31 单测通过；多协议思考强度与内置联网搜索工具循环已完成真实兼容网关实测；物理真机端到端体验待 Sideloadly 安装 `build 12` IPA 后复测）。区分：真实 API 测试 / 模拟接口测试 / 浏览器测试 / 原生模拟器测试 / 物理真机测试。

## 2026-12-16 Sola `0.2.0 build 12` 本地、真实 API 与 CI 验证

| 检查 | 命令 / CI Run | 结果 |
| --- | --- | --- |
| 公开仓库安全扫描 | 全局扫描临时测试密钥与局域网测试地址 | **通过**（0 命中） |
| Xcode 工程校验 | PowerShell 扫描 `ios/ChatDemo/*.swift` 与 `project.pbxproj` | **通过**（17 个 `.swift` 文件全部注册，缺失 `0`） |
| TypeScript | `pnpm type` | **通过**（0 errors） |
| Lint | `pnpm lint` | **通过**（0 warnings / 0 errors，173 files） |
| 单元测试 | `pnpm test` | **31/31 通过** |
| 真实多协议思考与搜索 API 实测 | 本地兼容网关 + `cn.bing.com` RSS + 客户端工具 Round 1/Round 2 | **通过**：OpenAI `reasoning_effort` (`none`=0 思考 tokens / `low`/`medium`/`high` 分档真实推理)；Anthropic `thinking` (`disabled`=9 tokens / `enabled` `1024`/`10240`)；`cn.bing.com` 中英文 RSS HTTP 200；客户端 `web_search` 工具二轮回传输出完整中文且零 `<｜DSML｜>` 泄漏 |
| CI Build iOS IPA | `Chruix/sola` `512c092` `#49808391439` | **success**（`build/ios-build12-ipa/Sola.ipa`，`3,543,034` 字节，SHA256 `32AFA4D6DD3F45A6A6EC9306EE66C8BDDDB531AA5964921BC0A90527F33EE34A`） |
| CI iOS Native UI Tests | `Chruix/sola` `512c092` `#49808391443` | **success**（浅/深双主题 XCUITest 通过；已目视核对 `04-native-settings-root` 与 `02b-native-plus-popover` 截图确认零裁切与单行排布） |
| CI iOS Simulator Matrix | `Chruix/sola` `512c092` `#49808391461` | **success**（已下载并核对 `iPhone 17 Pro` 浅/深截图） |
| CI Web E2E Tests | `Chruix/sola` `512c092` `#49808391325` | **success** |
| CI Build Android APK | `Chruix/sola` `512c092` `#49808391515` | **success** |
| `build 12` 物理真机 | iPhone 物理真机（待 Sideloadly 安装 `build 12` IPA） | **待侧载安装后实机复测** |

## 2026-12-16 路线 A `0.2.0 build 10` 验证状态

| 检查 | 命令 / CI Run | 结果 |
| --- | --- | --- |
| Xcode 工程校验 | PowerShell 扫描 `ios/ChatDemo/*.swift` 与 `project.pbxproj` | **通过**（17 个 `.swift` 文件全部注册，缺失 `0`，旧 WebView 引用 `0`） |
| TypeScript | `pnpm type` | **通过**（0 errors） |
| Lint | `pnpm lint` | **通过**（0 warnings / 0 errors，173 files） |
| 单元测试 | `pnpm test` | **31/31 通过** |
| Web 生产构建 | `pnpm build` | **通过**（785 ms） |
| GitHub Actions CI | `Chruix/chat-demo-ios` `baebfce4`（`#49775712037` 等 7 个工作流） | **阻塞未运行**（2s pre-job failure：`recent account payments have failed or your spending limit needs to be increased`） |
| Xcode 编译 / XCUITest / Simulator / 真机 | `Build iOS IPA` / `iOS Native UI Tests` / `iOS Simulator Matrix` | **未编译 / 未验证**（Windows 无 Xcode，待 CI 账单解除或 Mac 编译） |

## 2026-12-16 build 9 本地与 CI 验证（及 iPhone 13 物理真机 `build 8` 实测汇总）

| 检查 | 命令 / CI Run | 结果 |
| --- | --- | --- |
| iPhone 13 物理真机 `build 8` 实机检查 | Pinky 真机观察 `com.chruix.chatdemo.<team-id>` + `com.openai.chat` 对标 | 确认修复启动弹窗/键盘白条/`^ v ✓`/抽屉及菜单裁切/API 弹窗溢出/设置隔绝；定位出 6 项 UX 差距转 `build 9` 修复 |
| TypeScript | `pnpm type` | 0 errors |
| Lint | `pnpm lint` | 0 warnings / 0 errors（173 files） |
| 单元测试 | `pnpm test` | **31/31 通过** |
| 构建与同步 | `pnpm build && pnpm ios:sync && pnpm android:sync` | 通过（双端 `www` 同步） |
| Edge 功能 E2E | `$env:PW_CHANNEL='msedge'; npx playwright test --ignore-snapshots tests/e2e/app.spec.ts tests/e2e/features.spec.ts tests/e2e/s4-features.spec.ts tests/e2e/interaction-regression.spec.ts` | **96/96 通过**（覆盖单行输入胶囊、可移除搜索 Chip、仪表盘调节 `ModelEffortSheet`、无 Key `+` 可用、全屏中段滑动抽屉、Retina `VoiceOrb` 等） |
| Edge UI 审计 | `$env:PW_CHANNEL='msedge'; $env:UI_CAPTURE_STAGE='build9-audit'; npx playwright test tests/e2e/ui-audit.spec.ts` | **30/30 通过**（3 项目 × 10 用例，已目视核对 `build9-audit` 关键浅/深截图） |
| WebKit E2E | `pnpm test:e2e:webkit` | **54/54 通过**（mobile-light / mobile-dark） |
| CI Build iOS IPA | `Chruix/chat-demo-ios` `7e32ab0` `#49763646282` | **success**（Sola `0.1.5 build 9`，`build/ios-build9-ipa/ChatDemo.ipa` `4,855,402` 字节，SHA256 `8DD3C8E676BC59CDF6176248255A6832D47254778568E3E515D98C13C299E80C`） |
| CI iOS Native UI Tests | `Chruix/chat-demo-ios` `7e32ab0` `#49763646410` | **success** |
| CI iOS Simulator Matrix | `Chruix/chat-demo-ios` `7e32ab0` `#49763646497` | **success**（已下载并目视核对 `build/build9-ci/ios-simulator-matrix/ios-iPhone_17_Pro-{light,dark}.png`） |
| CI Web E2E Tests | `Chruix/chat-demo-ios` `7e32ab0` `#49763646654` | **success** |
| CI Build Android APK | `Chruix/chat-demo-ios` `7e32ab0` `#49763646503` | **success** |
| CI Android Emulator Test | `Chruix/chat-demo-ios` `7e32ab0` `#49763646379` | **失败**（Runner 启动超时 `Timeout waiting for emulator to boot`） |
| `build 9` 物理真机 | iPhone 13 物理真机（待 Sideloadly 安装 `build 9` IPA） | **待侧载安装后使用 Pinky 实机复测** |

## 2026-12-16 build 8 全量本地与 CI 验证

| 检查 | 命令 / CI Run | 结果 |
| --- | --- | --- |
| TypeScript | `pnpm type` | 0 errors |
| Lint | `pnpm lint` | 0 warnings / 0 errors（173 files） |
| 单元测试 | `pnpm test` | **31/31 通过**（含 `s5Features.test.ts` 原生密钥存储成功脱敏与失败保留回退单测） |
| 构建与同步 | `pnpm build && pnpm ios:sync && pnpm android:sync` | 通过（双端 `www` 同步） |
| Edge 功能 E2E | `$env:PW_CHANNEL='msedge'; pnpm exec playwright test tests/e2e/interaction-regression.spec.ts tests/e2e/s5-features.spec.ts tests/e2e/s4-features.spec.ts tests/e2e/p10-prompt-model.spec.ts tests/e2e/app.spec.ts --project=mobile-light --project=desktop-light` | **74/74 通过**；终版微调后 `interaction-regression --project=mobile-light` **10/10 通过** |
| Edge UI 审计 | `$env:PW_CHANNEL='msedge'; pnpm exec playwright test tests/e2e/ui-audit.spec.ts --project=mobile-light` | **10/10 通过**（已目视核对 `docs/qa/screenshots/ui-refactor/current/` 关键场景） |
| WebKit E2E | `pnpm test:e2e:webkit` | 全套 **52/52 通过**；终版微调后 `interaction-regression`（双主题）**20/20 通过** |
| CI Build iOS IPA | `Chruix/chat-demo-ios` `aa5423d` `#49719213642` | **success**（`macos-26` / Xcode 26.6，Sola `0.1.5 build 8`，`build/ios-build8-ipa/ChatDemo.ipa` `4,854,762` 字节，SHA256 `D8565643AC61727692A8FF557EC653ACA376E0425F9FC684DE68B987927E47DE`） |
| CI iOS Native UI Tests | `Chruix/chat-demo-ios` `aa5423d` `#49719213633` | **success** |
| CI iOS Simulator Matrix | `Chruix/chat-demo-ios` `aa5423d` `#49719213586` | **success**（已下载并目视核对 `build/build8-ci/ios-simulator-matrix/ios-iPhone_17_Pro-{light,dark}.png`） |
| CI Web E2E Tests | `Chruix/chat-demo-ios` `aa5423d` `#49719213671` | **success** |
| CI Build Android APK | `Chruix/chat-demo-ios` `aa5423d` `#49719213776` | **success** |
| 物理真机验证 | iPhone 13 物理真机（待 Sideloadly 安装 `build 8` IPA） | **待侧载安装后使用 Pinky 真机复测** |

## 2026-12-16 Sola S1–S5 全量本地与 CI 验证（历史阶段快照）

| 检查 | 命令 / CI Run | 结果 |
| --- | --- | --- |
| TypeScript | `pnpm type` | 0 errors |
| Lint | `pnpm lint` | 0 warnings / 0 errors（172 files） |
| 单元测试 | `pnpm test` | **29/29 通过**（含 `s4Features.test.ts` 5 项、`s5Features.test.ts` 5 项） |
| 构建与同步 | `pnpm build && pnpm ios:sync && pnpm android:sync` | 通过（主包生产编译 706 ms，双端 `www` 同步） |
| Edge 功能 E2E | `$env:PW_CHANNEL='msedge'; pnpm exec playwright test tests/e2e/s5-features.spec.ts tests/e2e/s4-features.spec.ts tests/e2e/p10-prompt-model.spec.ts tests/e2e/interaction-regression.spec.ts tests/e2e/app.spec.ts` | **96/96 通过**（desktop-light / mobile-light / mobile-dark） |
| Edge UI 审计 | `$env:PW_CHANNEL='msedge'; pnpm exec playwright test tests/e2e/ui-audit.spec.ts --project=mobile-light` | **10/10 通过** |
| WebKit E2E | `pnpm test:e2e:webkit` | **42/42 通过**（55.6s） |
| CI Web E2E Tests | `Chruix/chat-demo-ios` `b43b6f6` `#49628010111` | **success**（`type/lint/29 单测` + Playwright **132/132 通过**，6.8m） |
| CI Build iOS IPA | `Chruix/chat-demo-ios` `b43b6f6` `#49628010021` | **success**（`macos-26` / Xcode 26.6，Sola `0.1.5 build 6`，`build/ios-s5-build6-ipa/ChatDemo.ipa` `4,862,308` 字节，SHA256 `96620195...DA883`） |
| CI iOS Native UI Tests | `Chruix/chat-demo-ios` `b43b6f6` `#49628010210` | **success**（light 2/2 54.6s，dark 2/2 49.6s） |
| CI iOS Simulator Matrix | `Chruix/chat-demo-ios` `b43b6f6` `#49628010098` | **success**（`iPhone 17 Pro` 浅/深截图目视核对通过） |
| CI Build Android APK | `Chruix/chat-demo-ios` `b43b6f6` `#49628010031` | **success** |
| CI Android Emulator Test | `Chruix/chat-demo-ios` `b43b6f6` `#49628010007` | **超时失败**（`Timeout waiting for emulator to boot`，无运行时证据） |

## 2026-12-15 P10 系统提示词库与模型发现（历史阶段快照）

| 检查 | 命令 | 结果 |
| --- | --- | --- |
| TypeScript | `pnpm type` | 通过 |
| Lint | `pnpm lint` | 0 warnings / 0 errors（158 files） |
| 单元测试 | `pnpm test` | **19/19 通过**（原 16 + P10 新 3） |
| 构建 | `pnpm build` | rspack production 通过 |
| P10 新 E2E | `$env:PW_CHANNEL='chrome'; pnpm exec playwright test tests/e2e/p10-prompt-model.spec.ts` | **6/6 passed**（2 用例×3 projects） |
| 完整 Web E2E | `$env:PW_CHANNEL='chrome'; $env:UI_CAPTURE_STAGE='direct-port-final'; pnpm test:e2e` | **105 tests**：103 passed + 2 个 Windows 截图 UNKNOWN 落盘错误单跑 4/4 通过 → 105/105 |

- P10 覆盖：`promptModelSelection.test.ts` 3 单测（`resolveSystemPrompt` 的 date/time/model/未知变量；`normalizeSystemPromptPresets`；`mergeModelSelection` 增删保留去重）；`p10-prompt-model.spec.ts` 6 条（系统提示词库 新建→变量替换→发送→刷新→删除；模型选择器 拉取→搜索→勾选/取消→更新列表→保存 localStorage）。
- 证据与边界：本机 Windows，无 Xcode / iOS Simulator / Android Emulator；本轮无原生代码改动，仅 Chrome/Playwright（390×844 dpr3、1280×800）WebView 证据。
- 详细计划与验收见 `docs/qa/P10_SYSTEM_PROMPT_MODELS_PLAN.md`；记录见 `docs/PROGRESS.md` P10 段。

## 2026-12-15 chatgpt-ios-ui UI 直接移植（当前工作区最终状态）

| 检查 | 命令 | 结果 |
| --- | --- | --- |
| TypeScript | `pnpm type` | 通过 |
| Lint | `pnpm lint` | 0 warnings / 0 errors |
| 单元测试 | `pnpm test` | 16/16 通过 |
| 构建 | `pnpm build` | rspack production 通过 |
| 完整 Web E2E | `$env:PW_CHANNEL='chrome'; $env:UI_CAPTURE_STAGE='direct-port-final'; pnpm test:e2e` | **99/99 通过**（84 既有 + 15 新回归，desktop-light / mobile-light / mobile-dark） |
| UI 审计截图 | 同上 `ui-audit.spec.ts` 10 个场景 | 10/10 场景通过，70 张截图整理到 `docs/qa/screenshots/ui-refactor/direct-port-final/` |
| iOS 未签名 IPA | 推送至 `Chruix/chat-demo-ios` main `52a0182` 触发 `build-ios-ipa.yml` | **Build iOS IPA #49509562006 success**（40s）；`build/ios-direct-port/ChatDemo.ipa`，2,753,507 字节，SHA256 `CC918D08...DDB0`，0.1.5 build 2，未发布 Release |

- 直接移植范围：VoiceOrb/云场、悬浮顶栏与分段胶囊、欢迎页、输入区/附件气泡/思考仪表、抽屉推入 + 54px 圆角、设置全屏分组与线性图标；详见 `docs/qa/UI_DIRECT_PORT_PLAN.md`。
- 测试变更：移动能力开关断言由背景色改为 `aria-pressed`；移动抽屉关闭改为点击主界面遮罩 `关闭` 按钮。业务请求体、能力门控、流式回复、附件/本地解析、设置持久化/滚动恢复、安全区等断言保持。
- 新增 `tests/e2e/interaction-regression.spec.ts`：抽屉 380ms 过渡中途采样、设置页/菜单/模态入场动画、失焦前点击不丢失、语音 tab/CTA 往返回归、原生顶栏隐藏安全区释放。
- 证据与边界：截图只证明 Chrome/WebView（390×844 dpr3 与 1280×800），不证明 iOS 原生顶栏或真机；当前 SwiftUI 顶栏源码已通过 CI Release 编译（#49509562006）但未包含空白态变体，新 IPA 尚未安装到模拟器/真机，未发布 Release。

## 2026-12-15 Pinky 物理真机测试

| 项目 | 结果 |
| --- | --- |
| 设备 | iPhone 13 物理真机（iOS 27.2.1，1170×2532） |
| 已安装应用 | Chat Demo 0.1.5；不包含当前工作区未提交修复 |
| 网络与接口 | 局域网 mock HTTP/SSE；无真实第三方 API Key |
| 真机覆盖 | 设置与子页、当前模型、API 校验/模板/获取模型/测试连接/保存、能力门控、中英文、浅/深色/跟随系统、个性化背景、原生顶栏/抽屉/搜索/自动朗读/新对话、流式 reasoning/content/usage、Markdown/表格/代码/KaTeX、500 错误与重试、停止/版本/继续、自定义搜索注入、键盘/草稿、附件面板、会话重命名/删除确认（取消）、导出分享面板/导入文件选择器（取消）、后台/前台恢复、系统 TTS 路径与 ASR 占位失败 |
| 真机发现 | 13 项：10 项 Web/WebView 布局与逻辑问题、1 项帮助文案、2 项 `WKWebView` 原生问题 |
| 当前工作区修复 | 10 项 Web/WebView 问题与文案已修复并经 Chrome/Playwright 回归；2 项 Swift 修复仅源码修改，未编译、未真机验证 |
| 证据 | `docs/qa/screenshots/real-device-2026-12-15/`（33 张）与 `docs/qa/REAL_DEVICE_TEST_REPORT_2026-12-15.md` |

- 真机测试后已恢复：当前模型 `deepseek-v4-pro`、DeepSeek API、DeepSeek 原生搜索、DeepSeek ASR/TTS、跟随系统外观；临时 Mock Device 已删除。
- 按用户要求保留「真机测试会话」，未删除。
- 待新 IPA 复测：消息顶部安全区、空闲附件按钮、键盘遮挡附件面板、模型能力请求清洗、设置头部/键盘视口/滚动恢复、ASR 选项归一、API 状态位置、开关选中态，以及 2 项 Swift 修复。
- 未完成闭环：真实第三方 API、导出/导入实际保存与选择、相机/相册/文件实际上传、DeepSeek ASR 成功识别、强杀冷启动、Android 真机/模拟器。

## 2026-12-15 UI/UX 专项重构（当前工作区）

| 检查 | 命令 | 结果 |
| --- | --- | --- |
| TypeScript | `pnpm type` | 通过 |
| Lint | `pnpm lint` | 0 warnings / 0 errors |
| 单元测试 | `pnpm test` | 16/16 通过 |
| 构建 | `pnpm build` | rspack production 通过 |
| 完整 Web E2E | `$env:PW_CHANNEL='chrome'; pnpm test:e2e` | 84/84 通过（desktop-light / mobile-light / mobile-dark，约 4.5 分钟） |
| UI 审计截图 | `$env:UI_CAPTURE_STAGE='after-12'; $env:PW_CHANNEL='chrome'; pnpm exec playwright test tests/e2e/ui-audit.spec.ts --project=desktop-light` | 10/10 场景通过，70 张最终截图 |

- 覆盖：移动浅/深色空白页、聊天、富文本/公式/代码、输入能力、附件面板、键盘代理、侧栏、会话菜单、删除确认、对话搜索、设置根页与子页（当前模型/外观/字体/个性化/语音/搜索/数据）、API 列表/编辑/获取模型/成功/失败、Toast；桌面浅/深色欢迎、设置、数据、关于、API 编辑器、模型菜单、富文本。
- 证据：改造前 `docs/qa/screenshots/ui-refactor/before/`（20 张）；最终 `after-12/`（70 张）；中间 `after-1` 至 `after-11` 保留用于追溯。
- 关键回归：`src/index.html` 深色 theme-boot 由旧灰 `rgb(21,21,23)` 改为纯黑 `rgb(0,0,0)`；修复前完整 E2E 63/69，修复后 69/69。
- **未验证**：本机为 Windows，无 Xcode / iOS Simulator / Android Emulator；当前 `ios/ChatDemo/App.swift`、`WebView.swift` 改动未编译，当前 WebView 修复未装入新 IPA。已完成的物理真机测试针对已安装 0.1.5，不能替代当前未提交源码的新包验收。仓库此前 CI 成功记录属于之前版本。

## 分层与当前结果

| 层 | 工具/命令 | 内容 | 当前状态 |
| --- | --- | --- | --- |
| 类型 | pnpm type | tsc strict noEmit | 通过 |
| Lint | pnpm lint | oxlint（含 import/no-cycle/curly） | 0 error |
| 适配器与核心单测 | pnpm test（node:test + tsx） | 协议端点/流式/清洗、多模态、P10 提示词与模型筛选、S4/S5 核心纯函数与加密/VAD/发现/MCP 等 | **29/29 通过** |
| Web E2E | Playwright + Mock Server | 3 projects 全量覆盖 + WebKit 双主题；S5 本地 Edge + WebKit 全通过 | 本地 Edge **96+10** / WebKit **42/42**；CI `#49628010111` **132/132** |
| UI 审计 | `ui-audit.spec.ts` | 390×844 与 1280×800，浅/深色核心页面与交互状态截图 | 10/10 场景；`mobile-light` Edge 10/10，CI 全量包含 |
| Web 构建 | pnpm build | rspack production | 通过（主包 570 KB） |
| 物理真机 | Pinky / iPhone 13 物理真机 | iPhone 13，iOS 27.2.1，Chat Demo 0.1.5 旧包 | 探索性回归完成；Web 修复已验证，待侧载 S5 `build 6` IPA 真机复测 |
| iOS Simulator Matrix | ios-simulator-matrix.yml | macos-26 + Xcode 26.6 + iOS26 SDK，iPhone17 Pro/17/17e × light/dark 6 截图+日志 | S5 `#49628010098` **success**（目视核对通过） |
| iOS 原生交互 | ios-native-ui-tests.yml（XCUITest） | ChatDemoUITests 2 用例 × light/dark | S5 `#49628010210` **success**（light 54.6s，dark 49.6s） |
| iOS IPA build | build-ios-ipa.yml | macos-26 + Xcode26.6 unsigned IPA | S5 `#49628010021` **success**（Sola `0.1.5 build 6`） |
| Android APK | build-android-apk.yml | gradle debug APK | S5 `#49628010031` **success** |
| Android emulator | android-emulator-test.yml | Pixel6 API35 | S5 `#49628010007` 超时失败（`Timeout waiting for emulator to boot`），无运行时证据 |

## 复现

- 本地：pnpm install; pnpm type && pnpm lint && pnpm test && pnpm build; pnpm exec playwright install chromium; pnpm test:e2e（Windows 可 PW_CHANNEL=chrome）。
- mock 服务器：tests/e2e/mock-server.mjs（/v1/models、/v1/chat/completions SSE、/anthropic/v1/messages SSE、/search、/page、/__last）。
- iOS：推 Chruix/chat-demo-ios main；或 Actions workflow_dispatch。XCUITest 需 macos-26 + Xcode 26.6，模拟器 iPhone 17 Pro，--uitest-seed 注入测试配置与 zh-CN locale。

## 真实性边界

- 没有真实 API key，所以没有真实第三方模型 API 测试；OpenAI/Gemini/Anthropic/DeepSeek v4-pro 与真机模型/搜索测试均为本地 mock HTTP + SSE。DeepSeek v4-pro 的修复来自用户真机截图中的服务端报错文案，回归仅 mock。
- 已完成一轮物理真机探索性测试，但针对的是已安装 0.1.5 旧包；当前工作区修复尚未构建成新 IPA。iOS 模拟器结果来自此前 GitHub Actions，真机结论以 `REAL_DEVICE_TEST_REPORT_2026-12-15.md` 为准，不混用。
- iOS<26 的 legacy 顶栏仅编译，未旧系统模拟器实跑；Liquid Glass 只适用于 iOS26+。
- 截图是证据不是像素基线；未设严格像素阈值。Playwright 的 Web 测试不覆盖 SwiftUI 原生层，原生层由 XCUITest 覆盖。
- 新增测试/修复后同步更新本文件、docs/PROGRESS.md、CHANGELOG.md、docs/IOS_NATIVE.md。
