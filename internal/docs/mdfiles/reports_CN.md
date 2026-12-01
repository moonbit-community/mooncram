# 报告、诊断与颜色

## 断言失败报告（`FAIL`）

通过的用例不打印单独报告。当输出或退出码不匹配时，`test`、`update` 和 `update --dry-run` 都会向 **stdout** 输出 `FAIL` 报告：

```text
FAIL <canonical-file>:<command-line>
  $ <original command text>
  exit: expected <expected-status>, actual <actual-status>
--- expected
+++ actual
<diff hunks>
```

如何阅读 `FAIL` 报告：

- **实际侧采用预期语法**：差异包含 3 行上下文，`+++ actual` 会以**预期语法**呈现观测结果（包含 `(escaped)`、`(no-eol)`、非零 `[N]` 标记及保留的匹配模式），不是原始字节转储。
- **无标记用例**：打印单个 `--- expected` / `+++ actual` 差异块（覆盖 stdout 和退出码）。若 stderr 非空，末尾追加 `--- diagnostic stderr` 及规范化后的文本（确保结尾换行）。通过的用例不打印诊断 stderr。
- **双流（`@STDOUT` / `@STDERR`）用例**：仅为失败的内容约束生成差异，标题为 `--- expected @STDOUT` / `+++ actual @STDOUT` 或 `--- expected @STDERR` / `+++ actual @STDERR`。被忽略的流不生成差异。退出码只在头部展示一次。已在 stderr 差异中展示的内容不会再重复为 `--- diagnostic stderr`；被忽略的 stderr 在其他断言失败时仍可作为诊断展示。

## 错误诊断（`ERROR`）

解析、配置、目标解析、构建、超时和 I/O 错误均写入 **stderr**，附带能确定的最精确源码位置与执行上下文：

```text
ERROR <file>[:<line>[:<column>]]: <summary>
  <line> | <source before>⟦<highlighted range>⟧<source after>
  note: <related file>:<line>[:<column>]: <message>
  <line> | <related source excerpt>
  $ <original command text>
  phase: <resolve|build|start|run|capture>
  segment: <index>/<count> (<executable>)
  tool: <actual tool or artifact>
  cwd: <working directory>
  cause: <underlying reason>
  hint: <actionable suggestion>
--- captured <build|run> <stdout|stderr> (segment <index>/<count> (<executable>))
<captured output>
```

### 源码片段与行列号

- **从 1 开始计数**：行号与列号均为原始 Markdown 文件中从 1 开始的位置（包含列表和引用块前缀）。列号按 UTF-16 码元计数（制表符计 `1`，`😀` 计 `2`）。无法确定精确范围时，可能高亮整行并省略列号。
- **范围高亮（`⟦…⟧`）**：括号标出问题文本，空 `⟦⟧` 表示零宽定位点。关联位置通过 `note:` 展示，可用时附带源码片段。片段中的制表符、控制字符和字面 `⟦`/`⟧` 会被转义，但列号仍对应转义前的原始行。
- **按需展示字段**：仅打印可用字段。CLI 参数错误省略文件前缀；无命令的文档解析错误省略命令行；主位置或关联位置的源码片段已展示命令时，不再重复打印 `$ ...`。
- **原因与提示**：操作系统错误、依赖库错误和配置解析器详情显示在 `cause` 下；选项值校验错误包含选项名、实际值和合法范围/取值；参数语法错误保留上下文帮助信息。

### 执行错误中的捕获日志

构建失败、启动失败、远程保留状态码、读取错误和超时均会保留已捕获日志：

- **排列顺序**：先展示最终 stdout，再按管道段顺序展示各段未合并的 stderr。空日志省略，非空日志永不截断，成功构建的产物 JSON 不会重复展示。
- **标记说明**：
  - `; partial` 表示流在取消时未到达 EOF，仅包含已读到的字节。
  - `; escaped bytes` 出现在无效 UTF-8 错误中，完整展示带字节转义的原始序列。
- **错误后的日志回收**：直接管理的子进程被取消并回收期间，读取任务继续收集输出；清理完成后在原 `--timeout-ms` 期限内最多再等待 `100` 毫秒，不会因脱离管理的后代进程无限阻塞。最先记录的错误始终作为主错误，不会被清理阶段的次生错误覆盖。
- **超时诊断**：包含 `timed out after N ms (including build)` 以及最后的 `phase`、构建目标或尚未结束的管道段。`moonx` 内部的下载与运行归入 `run` 阶段；所有进程退出后仍在等待流 EOF 归入 `capture` 阶段。

## 颜色规则（`--color`）

颜色策略在文件发现完成后计算一次：

| 取值 | 行为 |
| --- | --- |
| `always` | 强制启用 mooncram 的 ANSI 颜色，忽略 `NO_COLOR` 和 `TERM=dumb`。 |
| `never` | 禁用 mooncram 的 ANSI 颜色。 |
| `auto` *（默认）* | 存在 `NO_COLOR`（即使为空）或 `TERM=dumb` 时关闭；否则仅当 `/dev/stdout` 是字符设备时启用（探测出错则关闭）。 |

`FAIL` 标题与删除行（`-`）为红色，新增行（`+`）为绿色；汇总行与 `ERROR` 不着色。`--color` 仅控制 mooncram 自身输出，不会剥离被测程序输出的 ANSI 转义序列，也不会改变被测程序的颜色策略。
