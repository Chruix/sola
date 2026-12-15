# Third-Party Notices

## chatgpt-ios-ui

This project first used design-system tokens and interaction patterns, and subsequently
translated the primary chat, composer, drawer, welcome, and settings UI component-by-component
from SwiftUI into React/CSS (see `docs/qa/UI_DIRECT_PORT_PLAN.md`), informed by:

- Project: `chatgpt-ios-ui`
- Repository: https://github.com/bryanrg22/chatgpt-ios-ui
- Reference revision: `dc6e6a52b14a67051f6534cc674cc32ddd9cb9d1`

The translation covers layout measurements, colors, typography rules, glass-control
structure, the deterministic `VoiceCloudField` cloud algorithm (`VoiceOrb`), the
`ThinkingGauge`, the drawer push/54px-radius shell, attachment popover, and settings
group-card system. Reference features outside this product's scope (accounts, memory,
plugins, Codex, Health, Finances, Space, temporary chat, etc.) were not imported. The
application keeps its own name, branding, real data model, business logic, and navigation.
No OpenAI or ChatGPT logo, trademark asset, or proprietary source code is included.

The reference project is distributed under the MIT License:

```text
MIT License

Copyright (c) 2026 Bryan Ramirez-Gonzalez and contributors

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```
