# 下一阶段差距分析（2026-12-15）

| 能力 | 现状 | 差距 / 下一步 |
| --- | --- | --- |
| 多模型协议 | deepseek/openai/anthropic 已适配；15 个供应商模板（新增 Gemini OpenAI 兼容、xAI、Mistral、Cerebras） | 其他原生协议未做；能力矩阵只有协议级（本轮加 vision 字段仅声明），模型级能力仍无；用量/停止/错误已有基础测试 |
| 多模态/文件 | DeepSeek Files API 附件上传可；OpenAI/Anthropic files=false、vision 未接 | 图片输入、多图、拍照、PDF/Word/TXT/MD 本地解析模块均未实现（P5 最高优先） |
| 语音 | DeepSeek ASR/TTS 接口（speech.ts）；无统一适配层 | P6：ASR/TTS 服务层、系统原生语音、独立配置、权限与中断 |
| 联网搜索 | 仅 DeepSeek deepseek_web_search/read_url；其他协议隐藏 | P7：独立搜索适配层、供应商原生、网页读取与引用 |
| 对话能力 | 自动标题仅 DeepSeek 扩展；上下文=全部上下文（getContextRounds）；无 token 预算/截断、无模型参数、无通用标题 | P8：通用自动标题、上下文长度管理、Token 统计、基础模型参数、长文本渲染 |
| 文档 | 已有 AGENTS/docs ARCH/DEV/PROGRESS/QA/DEVICE/IOS_NATIVE + 新 ROADMAP/PRD/TESTING/CHANGELOG | 已在 AGENTS 写入长期文档约束 |
