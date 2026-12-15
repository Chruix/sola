# 开发指南

## 环境

- Node.js 24（>=22.12 可）、pnpm 11/12。
- Windows：`pnpm build` 已改为 `scripts/build.mjs`（跨平台）；`pnpm dev` 是 rspack dev server（默认 8090）。
- 安装：`pnpm install`。仓库的 `pnpm-workspace.yaml` 仅是 pnpm 11 的构建脚本白名单（esbuild 属于 tsx 测试工具），不含多包配置。

## 日常命令

| 命令 | 说明 |
| --- | --- |
| `pnpm dev` | 开发服务器（http://localhost:8090） |
| `pnpm build` | 生产构建 → dist/ |
| `pnpm type` | `tsc -p tsconfig.json`（strict，noEmit） |
| `pnpm lint` | oxlint（含 import/no-cycle） |
| `pnpm test` | `node --import tsx --test src/services/api/__tests__/*.test.ts` |
| `pnpm ios:sync` | 把 dist 复制到 ios/ChatDemo/www（生成物不入库） |
| `pnpm format` | oxfmt（注意范围很大，只在要格式化时用） |

## 新增一个模型协议（步骤）

1. `src/services/api/protocols.ts`：把新值加入 `ApiProtocol`、`API_PROTOCOLS`、`isApiProtocol`、`API_PROTOCOL_CAPABILITIES`，并加相应 `api*Base` / `apiModelsUrl` 分支。
2. 新建 `src/services/api/你的协议.ts`：只 import `http.ts`（不能 import client.ts，oxlint import/no-cycle 会报）、`sse.ts`、`protocols.ts`、types；导出一个 `async function* streamXxxMessage(apiKey, body: CreateMessageRequest, signal, origin): AsyncGenerator<MessageStreamEvent>`，把流事件映射成内部六种事件。
3. `client.ts` 的 `streamChatMessage` 增分支；`modelListHeaders` 增鉴权头。
4. UI：`ApiSettings.tsx` 的 `PROTOCOL_LABEL/PROTOCOL_HINT` 加 i18n key，`providers.ts` 可加模板。
5. 单测：`src/services/api/__tests__/adapters.test.ts` 照现有 mock `fetch` + ReadableStream 用例写。
6. 跑 `pnpm type && pnpm lint && pnpm test && pnpm build`，并在浏览器里验证。

## 新增一个供应商模板

`src/services/api/providers.ts` 的 `API_PROVIDER_PRESETS` 加 `{ id, name, protocol, origin, models }`。只放公开官方地址与常见模型 ID，不放 Key。本地服务（Ollama/LM Studio）`keyOptional: true`。

## 测试方法（真实，不造假）

1. 静态：`pnpm type` → `pnpm lint` → `pnpm test` → `pnpm build`，看退出码为 0。
2. 浏览器：起 `python -m http.server 8090 --directory dist`，用浏览器打开。
   - 回归 DeepSeek：设置里默认配置应保留 protocol=deepseek 的完整功能（深度思考/智能搜索/上传按钮可见）。
   - 多协议：用可运行 mock server（`build/mock-openai-server.mjs`）在 localStorage 的 `chat-demo:api-configs` 加一条 `protocol:'openai', origin:'http://127.0.0.1:18080/v1'` 的配置；刷新后发送消息，应显示 `已思考` 的 reasoning_content 与正文，且 body 中只发送 `{model,messages,stream,stream_options}`。
   - 设置 UI：打开设置 → API 管理 → 编辑器有「接口协议」下拉与「快速填充模板」chips；点测试连接/获取模型要真发 GET `/v1/models` 并显示结果。
   - 个性化：设置 → 通用 → 字体大小/系统提示词/聊天背景，改完刷新仍生效。
3. iOS：`pnpm build && pnpm ios:sync` 后推 GitHub 触发 `build-ios-ipa.yml`；只有 macOS runner 能编。原生交互测试用 `ios-native-ui-tests.yml`（macos-26 + Xcode 26.6，iPhone 17 Pro，XCUITest target `ChatDemoUITests`，light/dark 各跑一次）；本地 Windows 无法运行 Xcode。
4. 发布：CI 成功后下载 `ChatDemo-ipa` artifact，核对 Info.plist 版本与 SHA256，再创建 GitHub Release；只上传 artifact 不发布 Release 会导致用户仍装到旧包。

## 发布与版本记录

- 版本号沿用 package.json（当前 0.1.5）；iOS MARKETING_VERSION/CURRENT_PROJECT_VERSION 与 Android versionName/versionCode 同步递增；提交信息用 `feat:/fix:/chore:`。
- `docs/PROGRESS.md` 每次有里程碑追加一条日期、改动、验证命令与结果、已知限制。
- iOS 有独立私有仓库 `Chruix/chat-demo-ios` 与 Release（见 PROGRESS）。

## 排错

- `pnpm` 报 ERR_PNPM_IGNORED_BUILDS：`pnpm-workspace.yaml` 的 `allowBuilds.esbuild: true` 必须存在（pnpm 11 读此文件）。
- `pnpm build` 报 rm 不是内部命令：用 `scripts/build.mjs` 的版本（已改）。
- `__API_ORIGIN__ is not defined`：构建期 define（rspack.config.ts 的 createConfig），单测里要显式 `globalThis.__API_ORIGIN__ = ...` 后再动态 import。
- 循环依赖：适配器只能 import `./http.js`，不能 import `./client.js`。