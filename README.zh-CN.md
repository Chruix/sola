# Sola

[English](README.md) | 简体中文

**Sola（0.2.0）** 是基于官方 [deepseek-ai/chat-demo](https://github.com/deepseek-ai/chat-demo)（MIT）二次开发的本地优先、极简风格多模型 AI 客户端，iOS 交互与视觉参考了 MIT 许可的 [chatgpt-ios-ui](https://github.com/bryanrg22/chatgpt-ios-ui)（详见 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)）。无需应用后端，API Key 与对话历史仅保存在本地设备。

- **iOS（`ios/`）**：**100% 纯原生 SwiftUI + iOS 26 Liquid Glass + GPU Metal + URLSession** 原生应用（GitHub Actions 自动构建未签名 `Sola.ipa`）。
- **Web（`src/`）**：纯静态 React 18 + TypeScript + rspack 单页应用，可直接构建 `dist/` 本地打开或静态部署。
- **Android（`android/`）**：Kotlin WebView 封装（GitHub Actions 自动构建 debug APK）。

## 运行（Web / Android）

准备 Node.js 22.12+ 和 pnpm：

```sh
git clone https://github.com/Chruix/sola.git
cd sola
pnpm install
pnpm dev
```

打开 http://localhost:8090 。

生成静态产物：

```sh
pnpm build
```

产物位于 `dist/`，可部署到静态服务器，也可直接打开 `dist/index.html`。直接打开时，浏览器和 API 服务需允许 `file://` 页面的存储与跨域请求。

## 功能

- 保存多套 API 配置（地址、Key、模型列表、接口协议），可从服务端获取可用模型，在输入框直接切换当前模型和 API。
- 移动端：iOS（`ios/`，纯原生 SwiftUI / iOS 26 Liquid Glass）与 Android（`android/`，Kotlin WebView），由 GitHub Actions 分别构建未签名 `Sola.ipa` 与 debug APK。
- 多模型接入：DeepSeek 原生、OpenAI 兼容（OpenAI、OpenRouter、硅基流动、Groq 等）、Anthropic 原生、Google Gemini 原生，以及 Ollama / LM Studio 本地模型自动发现；API 编辑页可一键套用供应商模板。
- 简单个性化：自定义系统提示词、聊天背景与正文字号。
- 多会话、自动标题、重命名与删除；编辑提问、重新生成和切换消息分支。
- 流式回答、深度思考、智能搜索、链接阅读与来源引用；支持停止和符合条件的继续生成。
- 附件上传、粘贴与拖拽，语音输入和回复朗读；移动端录音时输入框首行显示实时频谱。
- Markdown、代码高亮、KaTeX 公式和 Mermaid 图表。
- 简体中文与英文、浅色与深色主题、移动端布局、位置设置、历史导入导出。

## 数据

API 配置（地址、Key、模型）和设置保存在浏览器 localStorage，会话及附件原件保存在 IndexedDB，本地数据按浏览器用户配置和站点源（origin）隔离。发送对话、上传附件和使用语音功能时，相应内容会提交给配置的 API 服务。

设置中的历史导入导出使用 ZIP 格式。导入会在确认并校验成功后替换全部本地会话和附件；导出包含会话与本地可用的图片原件，不包含 API Key、设置或非图片附件原件。格式与保留范围见[历史导入导出](src/services/chat/history/README.md)。

设置 → 数据管理 → 删除所有对话，会在确认后清空全部本地会话、附件原件和未发送的草稿，停止正在生成的回复并回到新对话。API 配置和其他设置保留，已上传到 API 服务的文件不受影响。

## 开发

| 命令          | 用途                |
| ------------- | ------------------- |
| `pnpm dev`    | 启动开发服务器      |
| `pnpm build`  | 构建到 `dist/`      |
| `pnpm type`   | TypeScript 类型检查 |
| `pnpm lint`   | oxlint 检查         |
| `pnpm test`   | 适配层单元测试      |
| `pnpm format` | oxfmt 格式化        |

[rspack.config.ts](rspack.config.ts) 构建时默认连接 `https://api.deepseek.com`。`createConfig({ apiOrigin, devServer })` 支持自定义 API 地址和开发服务器代理；运行时也可在设置 → API 管理中覆盖地址并保存多套配置，自定义服务需允许页面的跨域请求并实现兼容的接口。测试连接和获取可用模型都使用 `GET /models`。

聊天默认使用 `deepseek-flash`，通过 Anthropic 兼容的 Messages / Files API 通信。API 配置的「接口协议」决定请求路径：DeepSeek 原生沿用现有能力；OpenAI 兼容使用 Chat Completions `/v1/chat/completions`（可接 OpenAI、OpenRouter、硅基流动、Ollama、LM Studio 等）；Anthropic 原生使用 `/v1/messages`。非 DeepSeek 协议按能力矩阵隐藏不支持的开关，详见 [architecture](docs/ARCHITECTURE.md)。每套 API 可配置多个模型，输入框可切换当前模型。语音使用 ASR / TTS 接口。请求使用搜索、链接阅读、标题和 `latest_reminder` 等扩展，接入服务需支持相应能力。附件实际支持的格式以服务端校验为准。

```text
src/
  app/                 应用布局、主题与全局样式
  components/          聊天、设置、Markdown 等界面组件
  i18n/                中英文文案
  services/
    api/               API 请求、SSE 与协议类型
    chat/              会话、消息分支、本地存储与历史导入导出
    markdown/          Markdown 解析、代码高亮与图表
    speech/            录音与朗读
  utils/               通用工具
```

## 许可证与第三方声明

[MIT](LICENSE)。本项目基于 [deepseek-ai/chat-demo](https://github.com/deepseek-ai/chat-demo)（MIT）二次开发，UI 参考与第三方声明详见 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)。构建会将许可证复制到 `dist/LICENSE`，分发时请一并保留。