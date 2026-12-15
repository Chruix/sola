# UI 反馈修复报告（动画消失 / 交互混乱）

> 日期：2026-12-15  
> 触发：用户反馈「页面过渡动画全部消失，交互逻辑非常混乱，bug非常多」  
> 修复提交：`b588302`（fix(ui): restore page transitions and fix swallowed composer taps）、`c4c0732`（test: stabilize settings scroll restore regression setup）

## 1. 根因

### 1.1 页面过渡动画全部消失（CSS 媒体查询优先级错误）

`src/app/App.module.css` 曾写：

```css
@media not all and (min-width: 768px) and (prefers-reduced-motion: reduce) {
  .main { transition: none; }
}
```

CSS 的 `not` 作用于整个逗号前的查询：`not (all and (min-width:768px) and (prefers-reduced-motion:reduce))`。在移动宽度下 `min-width` 为 false，整组为 false，`not` 后恒为 true，于是 **任意移动宽度**都命中 `.main{transition:none}`，把抽屉 380ms 推入/回退与 54px 圆角过渡全部去掉。修复：把 transition 放回基础 `.main`，`@media (prefers-reduced-motion: reduce)` 独立不再与 not 复合。

### 1.2 首次点击被吞（textarea 失焦立即折叠）

`ChatInput` 的 textarea `onBlur` 立即 `setComposerFocused(false)`。在会话已回复、草稿为空的 compact→展开态里，点击同输入区的 + / 麦克风 / 思考仪表 / 搜索 / 主按钮会先触发 textarea 失焦 → `compact` 重排 → 按钮在原位消失，第一次点击丢失，要再点一次。修复：blur 后延迟 140ms，检查 `document.activeElement` 仍在 wrapper 内则不收起；焦点回 textarea 时清除 timer。

## 2. 补回的动画（含 reduced-motion 关闭）

- 抽屉推入/回退：主界面 `.main` `transform 380ms cubic-bezier(.32,.72,0,1)` + `border-radius` 同步过渡（根因 1 修复后生效）。
- 设置：overlay 淡入、sheet 320ms 底部滑入（原有）、`.content`/`.pageContent` 的 `settings-page-in` 220ms 位移淡入。
- `Modal`：overlay 180ms 淡入 + content 220ms 上移缩放入场。
- `Menu`：140ms scale+淡入入场。
- 所有新增动画在 `@media (prefers-reduced-motion: reduce)` 下关闭。

## 3. 其他交互修正

- 移动端设置「外观」行移除“上下选择”chevron（它实际是跳转子页，不是内联选择器）。
- 语音按钮可访问名区分：CTA「开始语音对话」、主按钮「开始语音」、麦克风「语音输入」。
- 原生顶栏隐藏时（设置/对话搜索全屏打开）由 `data-native-top-visible=false` 把 `--native-top-extra` 归零，不再留下 46px 顶部空白。
- 回归中发现 Playwright 的 click 自动 scrollIntoView 会改变 scrollTop 测量起点，造成设置根页滚动恢复测试偶发 0；测试先 `scrollIntoViewIfNeeded()` 再设置测量起点（仅测试稳定化，不改生产逻辑）。

## 4. 验证

- 在只含本次修复的干净 worktree（`build/ui-fix-wt`，基于 `c4c0732`）执行：`tsc` 通过；oxlint 0 warnings/0 errors；`pnpm test` 16/16；`pnpm build` 通过；Playwright **99/99 通过**（84 既有 + 5 新交互回归 ×3 projects）。
- 新增 `tests/e2e/interaction-regression.spec.ts`：抽屉过渡中途采样（0.38s 过渡）、设置页/菜单/模态入场动画、失焦前点击不丢失、语音 tab/CTA 往返回归、原生顶栏隐藏安全区释放。
- 视觉证据：`docs/qa/screenshots/ui-refactor/ui-feedback-fix/`（70 张，clean worktree 跑 UI audit 生成）。
- **真实 Magpie 网关测试**（用户提供测试 key「Magpie」，不回显/不落盘）：本机 `http://127.0.0.1:3425` via `scripts/magpie-proxy.mjs`（`http://127.0.0.1:3426`），协议 OpenAI，模型 `auto/deepseek-v4.1-flash`；在 390×844 移动页真实发送「只回复：连接成功」约 3.0s 得到「连接成功」、出现 usage 行（↑47 · ↓36 tokens）并结束 loading，无 pageerror。
- iOS build number 2→3 已写入 `ios/ChatDemo.xcodeproj/project.pbxproj`。

## 5. 修复后的 iOS 未签名 IPA

- 将修复提交树推送到 `Chruix/chat-demo-ios` `main` → `58c85d9`；GitHub Actions **Build iOS IPA #49573405866** success（macos-26 / Xcode 26.6；Build unsigned app 与 Package IPA 全通过）。
- 产物：`build/ios-fix-ipa/ChatDemo.ipa`，2,753,834 字节，SHA256 `A16CA3CF1C23A8D912CED9370254252C522A7E3EEE0E7CB1C22ECB920AB187E3`；Info.plist：Chat Demo / com.chruix.chatdemo / 0.1.5 / **build 3** / iOS 16.0；zip 172 entries，`main.c891e1dc.js` 含 `settings-page-in` 与「开始语音对话」新 UI 标记。
- 未安装到 iOS Simulator / 真机复测，未发布 GitHub Release。