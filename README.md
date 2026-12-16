# Sola

English | [简体中文](README.zh-CN.md)

**Sola (0.2.0)** is a local-first, minimalist multi-model AI client built on the official [deepseek-ai/chat-demo](https://github.com/deepseek-ai/chat-demo) (MIT), with iOS UI inspiration from [chatgpt-ios-ui](https://github.com/bryanrg22/chatgpt-ios-ui) (MIT; see [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)). No application backend is required: API keys and conversations stay strictly on your device.

- **iOS (`ios/`)**: 100% pure native **SwiftUI + iOS 26 Liquid Glass + GPU Metal + URLSession** app (`Sola.ipa` built by GitHub Actions).
- **Web (`src/`)**: Pure static React 18 + TypeScript + rspack SPA — build `dist/` and open `dist/index.html` or host statically.
- **Android (`android/`)**: Kotlin WebView wrapper (`Sola-android-apk` debug APK built by GitHub Actions).

## Getting started (Web & Android)

Install Node.js 22.12+ and pnpm, then run:

```sh
git clone https://github.com/Chruix/sola.git
cd sola
pnpm install
pnpm dev
```

Open http://localhost:8090.

To build the static site:

```sh
pnpm build
```

The output is written to `dist/`. Deploy it to a static web server or open `dist/index.html` directly. Opening the file directly requires browser support for storage on `file://` pages and an API service that permits their cross-origin requests.

## Features

- Multiple API configurations with separate addresses, keys, model lists, and protocol; fetch available models from the service and switch the active model directly from the input box.
- Mobile: Pure native SwiftUI iOS 26 Liquid Glass app (`ios/`, Xcode 26 / iOS 16+) and Android (`android/`, Kotlin WebView), built by GitHub Actions as unsigned `Sola.ipa` and debug APK.
- Multi-model: DeepSeek native, OpenAI-compatible (OpenAI, OpenRouter, SiliconFlow, Groq, ...), Anthropic native, Google Gemini native, and local Ollama / LM Studio discovery; apply provider presets from the API editor.
- Simple personalization: custom system prompt, chat background, and message font size.
- Multiple conversations with automatic titles, renaming, and deletion; edit prompts, regenerate replies, and switch between message branches.
- Streaming replies, deep thinking, smart search, link reading, and source citations; stop generation or continue eligible replies.
- Upload, paste, or drag and drop attachments; use voice input and read replies aloud. A live audio spectrum appears in the first row of the input area while recording on mobile.
- Markdown, syntax highlighting, KaTeX math, and Mermaid diagrams.
- Simplified Chinese and English, light and dark themes, mobile layouts, location settings, and chat history import and export.

## Data and storage

Your API configurations (addresses, API keys, and models) and settings are stored in the browser's localStorage. Conversations and original attachments are stored in IndexedDB. Local data is isolated by browser profile and site origin. Sending messages, uploading attachments, and using speech features sends the relevant content to the configured API service.

History import and export in Settings use ZIP archives. After confirmation and successful validation, importing replaces all local conversations and attachments. Exports include conversations and locally available original images, but exclude API keys, settings, and original non-image attachments. See the [history import/export documentation (Chinese)](src/services/chat/history/README.md) for the archive format and preservation details.

Settings → Data → Delete all chats clears all local conversations, original attachments, and unsent drafts after confirmation. It stops ongoing replies and returns to a new chat. Your API configurations and settings are preserved; files already uploaded to the API service are not deleted.

## Development

| Command       | Description                  |
| ------------- | ---------------------------- |
| `pnpm dev`    | Start the development server |
| `pnpm build`  | Build into `dist/`           |
| `pnpm type`   | Run TypeScript type checks   |
| `pnpm lint`   | Lint with oxlint             |
| `pnpm test`   | Adapter unit tests           |
| `pnpm format` | Format with oxfmt            |

[rspack.config.ts](rspack.config.ts) uses `https://api.deepseek.com` as the build-time default. Use `createConfig({ apiOrigin, devServer })` to customize the API origin and development server proxy. At runtime, Settings → API can override the address and save multiple configurations; custom services must allow cross-origin requests from the app and implement compatible endpoints. Testing the connection and fetching available models both use `GET /models`.

Chat uses `deepseek-flash` by default through Anthropic-compatible Messages / Files APIs. The API configuration's protocol selects the request path: DeepSeek native keeps all existing capabilities; OpenAI-compatible uses Chat Completions `/v1/chat/completions` (OpenAI, OpenRouter, SiliconFlow, Ollama, LM Studio, ...); Anthropic native uses `/v1/messages`. Non-DeepSeek protocols hide unsupported switches via the capability matrix. See [architecture](docs/ARCHITECTURE.md). Each API configuration can list several models, and the active model is switched from the input box. Speech features use ASR / TTS endpoints. Requests include extensions for search, link reading, titles, and `latest_reminder`, so the configured service must support the corresponding capabilities. Supported attachment formats are determined by server-side validation.

```text
src/
  app/                 Application layout, themes, and global styles
  components/          Chat, settings, Markdown, and other UI components
  i18n/                English and Chinese translations
  services/
    api/               API requests, SSE, and protocol types
    chat/              Conversations, message branches, storage, and history import/export
    markdown/          Markdown parsing, syntax highlighting, and diagrams
    speech/            Audio recording and read-aloud playback
  utils/               Shared utilities
```

## License & Third-Party Notices

[MIT](LICENSE). Built on [deepseek-ai/chat-demo](https://github.com/deepseek-ai/chat-demo) (MIT); UI reference notices and third-party attributions are in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md). The build copies `LICENSE` to `dist/LICENSE`; include it when distributing the app.