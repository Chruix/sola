# AGENTS.md — 给代码代理与维护者的工作说明

本仓库是基于 [deepseek-ai/chat-demo](https://github.com/deepseek-ai/chat-demo) v0.1.4（MIT）二次开发的**多模型、移动优先 AI 客户端**。上游源码是根，不是可随意替换的脚手架。

## 先读什么

1. `docs/ARCHITECTURE.md` — 目录结构、数据流、统一模型适配层的设计。
2. `docs/DEVELOPMENT.md` — 开发命令、测试方法、如何新增协议/供应商。
3. `docs/PROGRESS.md` — 开发进度、已验证项、已知限制与待办。
4. `DESIGN_SYSTEM.md` — 语义颜色、文字层级、组件、动画、无障碍及原生/WebView 边界。
5. `ROADMAP.md` / `PRD.md` / `TESTING.md` / `CHANGELOG.md` — 路线、需求、测试与版本记录。
6. `THIRD_PARTY_NOTICES.md` — 参考项目的 MIT 许可、commit 与独立品牌边界。

## 不可违反的约定

- **直接复用上游**：优先改现有文件、复用既有组件与状态；不要从零重写 UI，不要引入无必要的依赖或热门概念。
- **不伪造功能**：没有真实实现的设置项不要放占位选项；每个能力必须有真实请求路径与可复现验证。测试结果必须来自实际命令。
- **本地优先**：不引入强制账号、云同步或应用后端。API Key 只存本机（Web 为 localStorage；移动端封装后续接系统安全存储）。
- **保留 DeepSeek 原有功能**：深度思考、智能搜索、附件、语音、分支、导入导出等不得回退。协议不支持的专属能力用能力矩阵隐藏，不发送未知字段。
- **所有改动要有文档**：功能/决策写进 `docs/PROGRESS.md` 或相应文档；改变接口要更新本文件。
- 遵循 MIT 许可：保留 `LICENSE` 与第三方声明。

## 常用命令

```sh
pnpm install
pnpm dev          # 本地开发 http://localhost:8090
pnpm type         # tsc --noEmit（严格模式）
pnpm lint         # oxlint
pnpm test         # 适配层单元测试（node --import tsx --test）
pnpm build        # 跨平台构建到 dist/（scripts/build.mjs）
pnpm ios:sync     # 把 dist 复制到 ios/ChatDemo/www（产物不入库）
```

> Windows 下不要直接运行上游原本的 `rm -rf dist && NODE_ENV=production ...` 片段；已改为 `scripts/build.mjs`。

## 关键目录

| 路径 | 说明 |
| --- | --- |
| `src/services/api/` | 协议类型、HTTP 公共层、协议适配器（client.ts 为 DeepSeek 原生；openai.ts；anthropic.ts；protocols.ts 能力矩阵） |
| `src/services/settings.ts` | 所有本机设置（localStorage）与 API 配置模型 |
| `src/services/chat/` | 会话、回复归并、分支、草稿、IndexedDB、历史导入导出 |
| `src/components/` | UI；设置相关在 `components/settings/` |
| `ios/` | SwiftUI + WKWebView 封装与 Xcode 工程 |
| `scripts/` | build、ios 同步、本地调试代理 |
| `docs/` | 架构、开发指南、进度记录 |

## 代码约定

- TypeScript strict，相对导入必须带 `.js` 后缀（NodeNext ESM）。
- CSS 用 CSS Modules；已有 `.module.css.d.ts` 的模块要同步补类名声明。
- 公共错误类型与请求封装在 `src/services/api/http.ts`：适配器不得导入 `client.ts`（避免 import/no-cycle，oxlint 会报错）。
- 新协议实现要新增到 `API_PROTOCOL_CAPABILITIES`，并按能力在 `ChatInput.tsx` 等处隐藏不可用的控件。
- 不要给非 DeepSeek 协议发送 `thinking / safety_check / tools / title` 等 DeepSeek 专属字段；由适配器自行清洗。
- UI 改动必须使用 `DESIGN_SYSTEM.md` 的语义 token 与基础组件；不在页面内新增硬编码主题色、随意圆角或仿系统玻璃效果。
- 视觉参考来自 MIT 许可的 `chatgpt-ios-ui`（commit `dc6e6a5`），品牌已焕新为 **Sola** 并完成“去蓝化”：默认强调色为极简素墨（浅色 `#141416`、深色 `#F4F3EF`），可选 4 套克制强调色（暖琥珀 / 陶土橘 / 鼠尾草 / 雾霭）；浅色画布纯白、深色画布纯黑，字体栈以系统 SF Pro / PingFang SC 为优先；不要退回旧 `#007AFF` / `#3863F2` 系统蓝或网页默认字体。
- 全站图标统一收敛为 `src/components/base/referenceIcons.tsx` 的 `1.8px` 线性 SVG 与 `ThinkingGauge.tsx`，不再混用或重新引入旧 DeepSeek 图标集及 `lottie-web`。
- 移动端模型选择放在「设置 → 当前模型」，保证 iOS 原生壳、Android 与浏览器一致；不要在 WebView 顶栏和原生顶栏各自实现一套模型入口。
- 原生层与 WebView 共享视觉规范，但系统玻璃、SF Symbols、触觉与系统材质只能由原生 API 实现。
- 未在真实平台运行的视觉改动必须标明“未验证”，浏览器截图不能替代 iOS Simulator / Android Emulator 证据。

## 修改后必须做

```sh
pnpm type && pnpm lint && pnpm test && pnpm build
```

并在浏览器里真实走一遍改动路径（见 `docs/DEVELOPMENT.md`），最后更新 `docs/PROGRESS.md` 的日期与证据。
## 长期文档约束（所有后续任务必须遵守）

1. 每次开始新任务前，主动读取相关项目文档，了解当前状态、历史决策及待办事项。
2. 开发前更新任务计划、实施范围及验收标准。
3. 每完成一个开发阶段，必须同步更新相关本地文档，包括进度、架构变更、测试结果及遗留问题。
4. 发生重大技术决策或架构调整时，记录选择原因、替代方案及实际影响。
5. 每次修复重要问题后，记录问题原因、修复方式及验证结果。
6. 每次发布新版本前，更新版本记录、使用说明、已知限制及测试报告。
7. 不允许将未实现或未验证的功能标记为完成。
8. 文档更新应作为阶段验收、代码提交及版本发布的一部分，不得拖延至整个项目开发结束后统一补写。
9. 保证后续任何接手项目的 Agent 或开发者，无需依赖历史聊天记录，即可通过仓库文档理解项目并继续开发。

## 文档地图

- ROADMAP.md — 产品路线图、阶段与优先级
- PRD.md — 定位/功能需求/范围/验收标准
- ARCHITECTURE.md（docs/）— 实际架构与决策
- DEVELOPMENT.md（docs/）— 环境/运行/构建/调试/部署
- DESIGN_SYSTEM.md — 设计原则、语义 token、组件规范、渐进原生化边界与视觉验收矩阵
- THIRD_PARTY_NOTICES.md — 第三方设计参考、MIT 许可文本与品牌独立性说明
- PROGRESS.md（docs/）— 当前进度/待办/阻塞/已知问题
- TESTING.md — 测试策略/设备适配矩阵/实际结果/复现
- CHANGELOG.md — 版本变更/修复/兼容性
- QA_REPORT.md、DEVICE_MATRIX.md、IOS_NATIVE.md（docs/）— 专项证据
- docs/qa/UI_DIRECT_PORT_PLAN.md — chatgpt-ios-ui 直接移植的架构决策、组件映射、真实功能替代与验收结果
