# 无 Xcode 条件下的 iOS UI 复测报告

> 日期：2026-12-16  
> 触发：用户反馈「还是有很多问题，没有Xcode你也要想办法去测试，不行就去网上找找开源项目，然后最终的验收你需要派一个独立的队友去审计，不受干扰」  
> 状态：进行中（初版；最终结果见文末补充）

## 1. 可用的无 Xcode 测试手段

1. **GitHub Actions iOS Simulator（macos-26 + Xcode 26.6）**：`ios-simulator-matrix.yml`（3 机型 × 浅深色），`ios-simulator-smoke.yml`，`ios-native-ui-tests.yml`（XCUITest 真实点击）。
   - 2026-12-16 00:58 在 `Chruix/chat-demo-ios` `main`（58c85d9）上重新派发：Matrix #49596169326 success、Smoke #49596184055 success、Native UI Tests #49596176460 **failure**。
2. **Playwright WebKit 27.2（Safari 引擎）**：安装 `node node_modules/@playwright/test/cli.js install webkit`，新增 `playwright.webkit.config.ts`（webkit-mobile-light / webkit-mobile-dark，testMatch app+interaction-regression），`pnpm test:e2e:webkit` 即可复跑。
3. 对照：Chromium Playwright 仍是主回归；WebKit 是离 Windows 上最接近 WKWebView 的引擎，用于发现 Safari/WebKit 独有缺陷。

## 2. 本轮发现的问题

### 2.1 WebKit IndexedDB 不能存 Blob → 本地文档上传必失败（真 bug，已修）

在 WebKit 2 个主题下跑 `app.spec.ts`：13/16 通过，3 条 local document upload 全失败。
- 控制台：`[storage] save session failed UnknownError: Error preparing Blob/File data to be stored in object store`；页面显示「对话或附件尚未保存到本机，关闭页面可能丢失，请重试」，请求里没有文档正文。
- 根因：`src/services/chat/db.ts` 的 `StoredFile.blob: Blob` 直接 put 到 IndexedDB。WebKit 的 IndexedDB 无法稳定序列化 Blob/File，会抛该 UnknownError（开源项目 Stirling-PDF PR #7314、OpenMAIC #910/#923 有相同修复：改存 ArrayBuffer）。
- 修复：`StoredFile` 允许 `bytes: ArrayBuffer` + `type`；`toStorableFile` 在写前把 Blob 转 `await blob.arrayBuffer()`（旧 Blob 记录仍可读）；`loadFile` 遇 bytes 用 `new Blob([bytes], {type})` 还原。增加 `pendingWrites`：`loadFile` 未查到记录时等待进行中的写入（转 ArrayBuffer 多一次异步 let 出，否则 streamReply 会读空）。
- 修复后：WebKit 下 app.spec **16/16**（浅色×深色共 32/32），interaction-regression **5/5**（浅深共 10/10），合计 **42/42**。

### 2.2 iOS Native UI Tests 的旧断言已过时（测试资产问题，已修）

- 2026-12-16 00:58 的 `iOS Native UI Tests` #49596176460 failure 只有一条：`ChatDemoUITests.swift:52 XCTAssertTrue failed - 原生标题 Chat Demo 应可见`。
- 原因：直译 chatgpt-ios-ui 的顶栏设计里**没有居中标题**（左侧菜单圆钮 + 右侧自动朗读/新对话胶囊），旧测试仍断言 `app.staticTexts["Chat Demo"]`；后续的 light/dark 也因首条失败未继续。
- 修复：删掉标题断言，改为「右侧自动朗读按钮在左侧菜单右侧（不重叠）」；新增 `testDirectPortWelcomeVoiceAndComposer`（欢迎页「开始语音对话」CTA →「按住说话」→「切换至键盘」）。

### 2.3 iOS Simulator Matrix 的 first screenshot 拍在 React 就绪之前

- iPhone 17 Pro light 的截图停在「正在加载对话...」（其余 5 张正常）。日志：主文档 17:00:20.03 才 load complete，而 workflow 的 `sleep 6` 在 17:00:20.3 就截图，React 首屏还没出来。
- 修复：`ios-simulator-matrix.yml` `sleep 6` → `sleep 12`，避免误报；不是产品缺陷。
- Simulator Smoke #49596184055 success：首次安装无 API 配置时进「Models & API → Edit API」属于`ensureApiKey` 的预期引导。

### 2.4 尚需留意的原生层一致性（未改，仅记录）

- iOS 原生顶栏仍为上一轮布局（左菜单圆钮 + 右侧 autoRead/newChat 胶囊），未跟随 Web 端新增的空白态「对话 / 语音」分段与圆形 autoRead；原生顶栏与 Web 顶栏在 iPhone 上不一致。这一项是既有设计决定/未完成移植，非本轮新回归。
- iOS Simulator 的浅色首屏若 6 秒内没读数据就出现 loading，是截图时机（见 2.3）。

## 3. 复现命令

- WebKit：`node node_modules/@playwright/test/cli.js install webkit` 后 `pnpm test:e2e:webkit`
- Chromium：`$env:PW_CHANNEL='chrome'; pnpm test:e2e`
- iOS Simulator：`gh workflow run ios-simulator-matrix.yml -R Chruix/chat-demo-ios --ref main` 等
