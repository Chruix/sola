# ROADMAP — 产品路线图

> 状态：2026-12-15。状态只有「已完成 / 进行中 / 待开始」三种；未经验证不标完成。与 docs/PROGRESS.md 冲突时以 PROGRESS.md 的日期记录为准。

## 产品方向

基于 deepseek-ai/chat-demo 二次开发的**独立、极简、稳定、以移动端为主的多模型 AI 客户端**。
坚持本地优先、无强制账号/云同步；优先复用成熟开源能力，不重复造轮子；不引入不必要复杂度。

## 阶段总览

| 阶段 | 内容 | 状态 |
| --- | --- | --- |
| P0 | 上游 v0.1.4 基线（多 API 配置、模型切换、流式、附件、语音、Markdown） | 已完成 |
| P1 | iOS WKWebView 封装、IPA CI、官方体验对齐、官方图标/Lottie | 已完成 |
| P2 | 统一模型协议适配层（deepseek/openai/anthropic）、供应商模板、个性化 | 已完成 |
| P3 | 工程质量审查、深色模式修补、去品牌化、Web/iOS Simulator 自动化、iOS26 Liquid Glass 顶栏 | 已完成 |
| P4 | **多模型协议完善**：更多协议/能力矩阵/供应商配置/模型切换/流式细节 | 进行中，最高优先 |
| P5 | **多模态与文件处理**：图片理解、多图片、拍照、PDF/Word/TXT/MD 本地解析 | 已完成 |
| P6 | **语音服务解耦**：统一 ASR/TTS 适配层、系统原生语音、独立配置 | 已完成（系统 ASR 未实现） |
| P7 | **联网搜索**：可扩展搜索适配层、结果/网页读取/来源引用、真实能力判定 | 已完成 |
| P8 | **对话能力完善**：通用自动标题、上下文长度管理、Token 用量、模型参数、长文本渲染、异常恢复 | 已完成 |
| D1 | **UI/UX 专项重构**：统一设计系统、移动端核心页面、浅深色一致性、视觉回归与渐进原生化评估；**直接移植 chatgpt-ios-ui 主界面** | 进行中（第一轮 token/核心页已完成；直接移植按 `docs/qa/UI_DIRECT_PORT_PLAN.md` 执行；原生待 macOS 验证） |
| P10 | **系统提示词库与模型发现**：多条自定义系统提示词、变量；一键拉取模型并搜索勾选添加 | 已完成 |
| P9（远期，仅留扩展位） | 长期记忆、MCP、私人智能体、自托管服务 | 不开发 |

## D1 — UI/UX 专项重构（当前最高优先）

### D1.2 — chatgpt-ios-ui 直接移植（2026-12-15 启动）

- 参考仓库已克隆到 `build/chatgpt-ios-ui`（提交 `dc6e6a5`），确认其为 iOS 26+ SwiftUI 库；当前项目为 React WebView，因此采用组件级翻译移植，保留 iOS 16+/Android/Web 与全部真实业务路径。
- 计划、组件映射、真实功能替代与非目标见 `docs/qa/UI_DIRECT_PORT_PLAN.md`；验收以该文件第 5 节为准。
- 范围：VoiceOrb/云场、悬浮顶栏与分段胶囊、欢迎页、消息区、输入区/附件气泡/思考仪表、抽屉推入+54px 圆角主界面、移动设置根页/子页与桌面设置视觉对齐。
- **已完成（WebView，2026-12-15）**：按计划完成组件级直接移植（VoiceOrb/云场、悬浮顶栏与分段胶囊、欢迎页、消息区、输入区/附件气泡/思考仪表、抽屉推入 + 54px 圆角、移动设置全屏分组与图标体系）。`pnpm type/lint/test(16/16)/build` 通过，Playwright **84/84** 通过；最终 70 张证据在 `docs/qa/screenshots/ui-refactor/direct-port-final/`。
- **未验证/待办**：本机无 Xcode；iOS 原生顶栏源码仍为上一轮实现，未包含空白态分段与圆形操作变体，当前 WebView 改动未装入新 IPA，真机/模拟器验收仍待 macOS 环境。

暂停新增业务能力。当前状态（2026-12-15）：

1. **已完成**：建立 `DESIGN_SYSTEM.md` 与 `--ui-*` 语义 token；参考 MIT 许可的 `chatgpt-ios-ui`（commit `dc6e6a5`）采用 `#3863F2` 钴蓝、纯白/纯黑画布、SF Pro / PingFang SC 字体栈与 iOS 分组尺寸；许可写入 `THIRD_PARTY_NOTICES.md`。
2. **已完成（WebView）**：重构主聊天、空白态、移动顶栏、模型选择（设置 → 当前模型）、输入区、附件面板、侧栏、设置首页与子页、模型/API 配置、菜单、弹窗、Toast、Markdown 富文本与深浅色。
3. **已完成（WebView）**：统一 44pt 触控、键盘安全区、横向溢出检查、reduced-motion、设置 26px 卡片/52px 行高、输入区 28px 圆角与紧凑玻璃胶囊；修复移动端附件按钮位置、语音设置圆角、头像强调色、深色抽屉边界与首屏深色背景。
4. **已完成（WebView 证据）**：改造前 `before` 20 张；最终 `after-12` 70 张；完整 Playwright 69/69；`pnpm type/lint/test/build` 全部通过。
5. **源码已调整、未验证**：`ios/ChatDemo/App.swift` 原生顶栏改为左侧圆形玻璃菜单 + 右侧操作胶囊；本机无 Xcode / iOS Simulator，未编译、未截图，不能标为完成。
6. **待开始（需 macOS）**：iPhone 13 及当前 iPhone 模拟器浅/深色与键盘/侧栏/设置交互验收；Android Emulator 当前改动验收；原生设置导航/附件菜单的渐进迁移评估。

验收：核心页面浅/深色截图完整；无横向溢出和组件风格混杂；现有业务请求与数据路径不回退；`pnpm type/lint/test/build` 与 Playwright 回归通过。原生迁移不得以未经 Xcode 编译的代码冒充完成。

## P10 — 系统提示词库与模型发现（2026-12-15 已完成）

- 计划、范围与非目标：`docs/qa/P10_SYSTEM_PROMPT_MODELS_PLAN.md`。参考 DeepSeek Harness 的「获取可用模型」选择器与提示词变量机制；**不是做 harness**（不引入 agent loop / 工具 / 插件 / preset 体系）。
- 范围：系统提示词库（多条命名、启用/新建/编辑/删除、{{date}}/{{time}}/{{model}} 变量、旧 systemPrompt 迁移）；模型发现（获取模型后打开可搜索复选选择器，已配置预勾选，更新列表合并，未列出模型保留）。
- 验收：`pnpm type/lint/test/build` 通过；新增 P10 单测与 Playwright 覆盖；全量 Playwright 无回归；文档同步。

## P4–P8 优先级与验收

1. **P4 多模型协议**（P0）
   - 完善 DeepSeek / OpenAI Compatible / Anthropic 原生协议；补必要主流协议（如 Google Gemini OpenAI-compatible 入口）。
   - 统一 capability set 驱动 UI 与请求构造；任何不支持的字段不得发送。
   - 验收：适配器单测、mock 服务 E2E、type/lint/test/build。
2. **P5 多模态与文件**（P0）
   - 视觉模型：图片理解、多图、拍照；本地解析 PDF/Word/TXT/Markdown（独立附件处理模块）。
   - 按模型能力选原生 file input / 本地解析；大小限制、上传状态、异常与隐私。
3. **P6 语音解耦**（P1）
   - ASR/TTS 统一适配层；系统原生语音 + 可配置第三方；独立选择对话/ASR/TTS 服务；移动端录音/播放/中断/权限。
4. **P7 联网搜索**（P1）
   - 供应商原生搜索能力 + 可扩展搜索服务层；结果、read page、引用；不伪造来源。
5. **P8 对话能力**（P1）
   - 通用自动标题、跨供应商上下文兼容、上下文长度/截断、Token 统计、基础参数、长文本/Markdown/公式/代码渲染优化、搜索/异常恢复/持久化。

## 非目标

Dot/Muse 类私人智能体、主动消息/定时任务、长期记忆、MCP、知识库、自主任务、独立业务后端、云同步、云电脑。只保留合理扩展位。UI 重设计已由 D1 单独立项，不再列为非目标。

## 约束

- 本地优先、无强制后端；API Key 安全存储；数据导入导出。
- 新能力必须真实可用并验证，不能伪造；不能把未实现/未验证标为完成。
- 每一阶段：实际开发 → 运行测试 → 修复 → 回归 → 更新文档 → 提交 → 下一阶段。
