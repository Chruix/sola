# Chat Demo for iOS

这个目录把 `chat-demo` 的静态 Web 应用封装成一个原生 iOS 应用：

- SwiftUI 窗口 + `WKWebView`
- 通过自定义 `app://localhost` scheme 从 App Bundle 的 `www/` 加载网页，保证 localStorage / IndexedDB 和 fetch 的行为接近普通网页
- 支持网页里的 `<input type="file">`（照片、视频、文件）和 blob 下载（聊天记录导出）
- `www/` 在构建时由 `scripts/sync-ios.mjs` 从 `dist/` 同步，不提交生成物

## 本地构建前

```sh
pnpm build
pnpm ios:sync
```

然后用 Xcode 打开 `ios/ChatDemo.xcodeproj`。

## GitHub Actions

`.github/workflows/build-ios-ipa.yml` 会在 `macos-15` runner 上：

1. 安装 Node/pnpm 依赖并构建 Web 资源
2. 把 `dist/` 同步到 `ios/ChatDemo/www/`
3. 用 `xcodebuild` 编译无签名的 `ChatDemo.app`
4. 打包为 `ChatDemo.ipa` 并上传 artifact

未签名 IPA 不能直接安装，需要使用 Sideloadly / AltStore / TrollStore 等工具，以自己的 Apple ID 或开发者证书重签后侧载。
## iOS 26 Liquid Glass 顶栏

iOS 26+ 使用 SwiftUI GlassEffectContainer + glassEffect 的原生顶部导航（菜单/标题/自动朗读/新对话，SF Symbols）。iOS <26 用系统 ultraThinMaterial 降级。原生按钮往 Web 发 window.__chatDemoNativeBridge 调用，Web 回传 nativeState。构建使用 macos-26 runner / Xcode 26 SDK。
