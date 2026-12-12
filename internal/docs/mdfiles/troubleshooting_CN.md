# 排错指南：快速定位与修复失败

排错时建议先聚焦单个失败文档（将下文中的 `tests/example.md` 替换为你的文件路径），让源码位置、诊断报告和后续命令都指向同一个目标。测试本地包时，务必从包含 `moon.mod` 的模块根目录启动。

## 标准排错流程

1. **先不执行代码，静态校验结构**：
   ```sh
   mooncram check tests/example.md
   ```
   校验 Markdown 围栏、预期语法、`#cwd`/模块声明及当前文件系统中的本地目标，不构建、不下载远程包、不运行代码。（若某脚本由前面用例动态生成，`check` 可能会报缺失，需用 `test` 验证。）
2. **关闭着色并运行测试**：
   ```sh
   mooncram test tests/example.md --color never
   ```
   - stdout 中的 `FAIL` 表示用例正常跑完，但输出或退出码不符合预期。
   - stderr 中的 `ERROR` 表示解析、配置、目标解析、构建或执行未能完成；重点查看源码位置、`phase`、`cwd`、`tool` 与捕获日志。
3. **判断是修代码还是更新预期**：
   - **程序缺陷 / 回归**：修复代码后重跑 `test`，不要用 `update` 掩盖回归。
   - **有意行为变更**：按“预览 → 应用 → 复测”的顺序更新：
     ```sh
     mooncram update tests/example.md --dry-run
     mooncram update tests/example.md
     mooncram test tests/example.md --color never
     ```
     应用前审阅完整差异（包括已通过用例和围栏的规范化），并在三条命令中使用相同的 `--target`、`--release` 与 `--timeout-ms`。

> `test` 与 `update --dry-run` 都会以当前用户权限直接执行程序，没有沙箱隔离。

## mooncram 退出码速查

以下是 **mooncram 自身**的退出码，与被测程序的预期 `[N]` 退出码相互独立（例如被测程序返回 `2` 且匹配 `[2]` 时，`mooncram test` 返回 `0`）。

| 退出码 | 含义 | 下一步操作 |
| --- | --- | --- |
| `0` | 命令无错误完成（`test` 全部通过；`check` 静态通过；`update`/dry-run 无错误完成，即使打印了 `FAIL`）。 | 执行过 `update`/dry-run 后，再运行 `test` 确认断言通过。 |
| `1` | `test` 存在断言不匹配，但没有执行错误。 | 查看差异，决定修复程序或执行 `update`。 |
| `2` | 参数错误、发现/解析/构建/执行错误，或未找到用例（错误优先级高于断言失败）。 | 先修复 `ERROR` 再信任测试结果。 |

## 常见症状速查表

| 症状 | 常见原因与检查点 | 建议操作 |
| --- | --- | --- |
| `no mooncram cases found` | 文件后缀须为小写 `.md`；测试块须为反引号 `mooncram` 围栏并含 `$ ` 命令；外层示例围栏会遮蔽内层围栏；仅含 `#cwd` 的配置块不算用例；目录扫描会跳过隐藏项、`_build`、`target` 及目录符号链接。 | 显式传入文件路径 `mooncram check tests/example.md`，检查围栏与命令前缀。 |
| 找不到脚本 | 相对脚本路径相对于 `#cwd` 或规范文档的父目录解析，不是启动目录。检查拼写、`.mbtx` 后缀或是否由先前用例生成。 | 修正路径后重跑 `check`（若为动态生成，用 `test` 验证）。 |
| `#cwd` 目录不存在 / 文档内零用例执行 | 文档中所有 `#cwd` 目录必须在执行任何用例前就已存在。相对路径以文档目录为基准，引号会原样成为目录名的一部分。 | 提前创建目录或修正 `#cwd(...)`，再运行 `check`。 |
| 缺少模块或模块名不匹配 | 启动目录必须直接包含 `moon.mod`（不向上查找父目录）。围栏声明须与 `moon.mod` 的 `name` 完全一致，目标须写完整包名。`#cwd` 不影响模块查找。 | `cd` 到模块根目录，修正围栏或目标名称后重跑 `check`。 |
| `no executable package`（`phase: resolve`） | 包目录缺少 `moon.pkg`，或未声明 `pkgtype(kind: "executable")`、`pkgtype = {"kind": "executable"}`、`options("is-main": true)`；或包跨越了嵌套 `moon.mod` 或符号链接边界。 | 修复 `moon.pkg` 或包路径后重跑 `check`。 |
| `failed to resolve MoonBit toolchain` | 启动 `PATH` 中首个可执行 `moon` 必须解析到完整安装（含 `bin/moonc`、`include`、`lib/core`；Windows 带 `.exe`）。不回退到后续 `PATH` 条目，不支持版本管理器 shim。 | 修复该安装或将完整安装的 `bin` 放在 `PATH` 首位后重跑 `test`（`check` 不校验工具链）。 |
| `failed to start` 指向 `moonrun` 或 `moonx` | 配套工具固定取自选中 `moon` 的 `bin` 目录（不回退其他 `PATH`，段内 `PATH=...` 也不切换安装）。查看报错中的 `tool` 路径和系统错误。 | 补齐缺失的配套工具，或切换启动 `PATH` 至完整工具链。 |
| 构建失败（`phase: build`） | 编译/依赖错误、缺少 `main`，或原生后端缺少 C 工具链。构建失败不能满足 `[N]`。 | 查看捕获的构建日志，修复后用相同后端重跑 `test`。 |
| 超时（`timed out after N ms`） | 单用例期限覆盖工具链解析、本地构建、远程下载、执行和输出捕获。结合 `phase` 和 `partial` 日志判断是死循环/阻塞还是构建下载耗时。 | 修复挂起；若确实需要更长时间，增大 `--timeout-ms 120000`。 |
| 输出看似一致却失败 | 检查退出码、尾随空格、制表符、空行、ANSI 转义和末尾换行。只有 CRLF 会规范化为 LF。差异以预期语法呈现而非原始字节。 | 运行 `test --color never`，观察 `+++ actual` 一侧的 `(escaped)` 和 `(no-eol)`。 |
| 出现意外 stderr 仍通过 | 无标记用例默认只检查 stdout。 | 改用成对的 `@STDOUT` + `@STDERR (empty)`（或 `@STDOUT (ignore)` + `@STDERR`）并重跑 `test`。 |
| `update` 打印 `FAIL` 但显示 `updated 0` | 文档中任意执行错误都会阻止该文档的全部更新（查看 `ERROR` 和 `Not updating ...`）。并发修改或校验失败也会阻止写入。 | 修复错误后重跑 `update --dry-run`，审阅、应用并复测。 |
| `update --dry-run` 打印 `FAIL` 却返回 `0` | `update`/dry-run 返回 `0` 只代表操作无错误完成，不代表断言通过。 | 判断是否通过及 CI 门禁务必使用 `mooncram test`。 |

## 不可见字符速记

- **完全空输出**：不写任何输出行。
- **单个换行符（`"\n"`）**：写一行 `"" (escaped)`。
- **末尾无换行**：在最后一行加上 ` (no-eol)`。
- **被测程序的 ANSI 颜色**：`--color never` 只关闭 mooncram 自身的着色，不会剥离被测程序输出的 ANSI 转义序列。
- **避免整行 `* (glob)`**：保留稳定前缀，仅放宽确实会变化的字段。
