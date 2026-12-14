# Chat Demo for Android

`android/` 是 chat-demo 的原生 Android WebView 封装（Kotlin + Gradle）：

- `MainActivity` 用 `WebViewAssetLoader` 把 App Bundle 里的 `assets/www` 映射到 `https://appassets.androidplatform.net/assets/www/index.html`，得到稳定的 https origin（localStorage / IndexedDB / fetch 与网页一致）。
- 启用 JavaScript、DOM storage、Database；`usesCleartextTraffic=true` 与 `MIXED_CONTENT_ALWAYS_ALLOW` 允许本地模型服务（http://localhost:11434 等）。
- `WebChromeClient.onShowFileChooser` 接上系统文件选择器；`onBackPressed` 支持 WebView 返回。
- 构建前先 `pnpm build` 再 `pnpm android:sync`，把 dist 复制到 `app/src/main/assets/www`（不提交）。
- CI：`.github/workflows/build-android-apk.yml` 在 ubuntu-latest 上用 JDK 17 + Gradle 8.11.1 构建 debug APK 并上传 artifact `ChatDemo-android-apk`（app-debug.apk，debug 签名可直接安装）。

本地（需 Android SDK）：
```sh
pnpm build && pnpm android:sync
gradle -p android assembleDebug
```
