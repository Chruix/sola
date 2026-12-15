# 无 Xcode 条件下的 iOS UI 复测报告

> 日期：2026-12-16  
> 触发：用户反馈「还是有很多问题，没有Xcode你也要想办法去测试，不行就去网上找找开源项目，然后最终的验收你需要派一个独立的队友去审计，不受干扰」  
> 状态：完成（最终 build 4 验证结果见 §4；独立队友审计见 §5）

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

## 4. 最终 build 4 验证（2026-12-16 01:30–01:36）

- 推送修复树到 Chruix/chat-demo-ios main → `ffa289d`（含 db.ts WebKit 修复、playwright.webkit.config.ts、XCUITest 更新、sleep12、build number 4）。
- **Build iOS IPA #49602355438 success**：`build/ios-build4-ipa/ChatDemo.ipa`，2,756,582 字节，SHA256 `CE4F9218EC0A8448E5E11E300512FD68E6251EC829C5A1D402E1C1AB9315DBC7`；Info.plist 0.1.5 / **build 4** / iOS16.0，zip 172 entries，含 ArrayBuffer 标记。
- **iOS Native UI Tests #49602355347 success**（light + dark，包含新 `testDirectPortWelcomeVoiceAndComposer`；旧标题断言已移除）。
- **iOS Simulator Matrix #49602355482 success**：3 机型 × 浅深 6 张图全验收；iPhone17 Pro light 不再停在加载中（sleep12 后显示欢迎页）。
- **Web E2E Tests #49602355366 success**。本地 Chromium 全量：首次 104/105 passed（唯一失败是 Windows 截图覆盖写 `UNKNOWN: unknown error, open ...png`，不是断言）→ `ui-audit.spec.ts` capture 加 3 次重试（commit 6192afe）→ 重跑 **105/105 passed**（5.4m）。
- 本地静态：pnpm type/lint 0/0；pnpm test 19/19；pnpm build 通过。WebKit：42/42。
- 证据：`docs/qa/screenshots/no-xcode-ios-retest-2026-12-16/matrix` 已更新为 build4 的 6 张截图；`ios-simulator-smoke.png`。

## 5. 独立队友审计（fresh context）

- 按用户要求派独立 subagent `independent-auditor`（不继承主会话上下文、禁止改文件、要求不得信任报告原文，自行用 git/gh/文件读取核对）。结论：**PASS**（无阻塞项）。
- 独立核实：0f21360 及后续提交的真实存在与 diff；db.ts 全 311 行代码审读；`playwright.webkit.config.ts --list` 42 tests/2 files；`build/e2e-final-105b.log` 105 passed；build4 IPA SHA256 与 build 4 plist；4 个 4960235… workflow conclusion success 且 headSha=ffa289d；6 张 matrix 截图与下载 zip 的逐文件 SHA 一致；XCUITest 日志 light/dark 各 2 tests 0 failures。
- 非阻断发现：① PROGRESS 的 99/99 旧数字——已改 105/105；② WebKit 42/42 无逐条 stdout 留档——已补 `docs/qa/evidence/webkit-e2e-final.txt` 重跑；③ db.ts bytes/旧Blob/pendingWrites 无单独单测（由 WebKit E2E 覆盖）、webkit 未接 CI——记为后续建议；④ 工作区有此前测试遗留下的未提交截图——清理。⑤ 已披露的 iOS 原生顶栏未跟 Web 新的空白态分段设计（未改、非本轮回归）。
