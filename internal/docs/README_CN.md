# 嵌入式 CLI 文档

[English](README.md)

本包包含通过 `mooncram docs --list` 和 `mooncram docs <document-name>` 提供的内嵌英文参考文档。这些文档主要面向 mooncram CLI 用户，他们通常不会直接克隆本仓库或阅读源码。

## 编写原则

优先描述用户可以直接通过 CLI 观察和验证的行为：

- **命令与语法**：子命令、选项、默认值、前置条件，以及 Markdown 与命令语法。
- **可观察的结果**：路径与工作目录解析规则、stdout/stderr、退出码、诊断输出及文件改动。
- **自包含示例**：明确写出所需文件、工具和启动目录，避免依赖未说明的仓库上下文。
- **边界与排错**：说明影响使用流程的限制和边界情况，并给出检查或修复方式。

内部类型、辅助函数和调用流程等实现细节应写在代码注释中，除非它们直接用于解释用户可见的行为结果。

## 文档维护流程

1. 编辑 [`mdfiles/`](mdfiles/) 目录下的 Markdown 源文件（同时维护英文 `<topic>.md` 与中文 `<topic>_CN.md`）。
2. **不要**直接编辑生成的 `.mbt` 文件——[`moon.pkg`](moon.pkg) 中的 `embed` 规则会根据 `mdfiles/` 中的英文源文件自动重新生成。
3. 主题名称、列表摘要和内嵌常量均在 [`export.mbt`](export.mbt) 中注册。
4. 修改后运行 `moon check`、`moon test` 和 `node e2etests/integration.mjs`，重新生成 `.mbt` 文件并验证文档内容及示例与当前 CLI 行为一致。
