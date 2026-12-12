# 预期结果、逐行匹配与退出状态

默认情况下，测试用例断言 **stdout** 和程序退出码 **`0`**，不对 stderr 做断言。如需检查 stderr，必须在用例中同时写出 `@STDOUT` 和 `@STDERR` 两个标记（各一次）：

- 使用 `@STDOUT (ignore)` + `@STDERR` 只断言 stderr。
- 使用 `@STDOUT` + `@STDERR (empty)` 在检查 stdout 的同时要求 stderr 无输出。

末尾 `[N]` 指定被测程序的预期退出码，与 mooncram 自身的退出码相互独立。程序返回 `2` 可以通过以 `[2]` 结尾的用例，全部用例通过时 `mooncram test` 返回 `0`。构建失败与超时属于执行错误，永远不会匹配 `[N]`。

## 共用示例脚本

下文中的转义示例和双流示例共用同一个脚本。先安装 `mooncram` 和完整的 MoonBit 工具链，并将其 `bin` 目录加入 `PATH`。本脚本只导入 `moonbitlang/core` 标准库包，无需 `moon.mod`、仓库副本或任何外部下载。

```text
demo/
└── tests/
    ├── output.mbtx
    ├── escaped.md
    └── streams.md
```

**`tests/output.mbtx`**：

```mbt
---
import {
  "moonbitlang/core/async",
  "moonbitlang/core/async/stdio",
  "moonbitlang/core/env",
}
---

async fn main {
  match @env.args().get(1).unwrap_or("result") {
    "result" => @stdio.stdout.text.write("result\n")
    "special" => {
      @stdio.stdout.text.write("$ this is output\n[2]\n```\n")
      @stdio.stdout.text.write("\u001b[31mred\u001b[0m\n\nfinal text")
      @env.exit(3)
    }
    "--invalid" => {
      @stdio.stderr.text.write("error: invalid argument\n")
      @env.exit(2)
    }
    _ => @env.exit(3)
  }
}
```

## 选择匹配策略

优先使用固定输入和精确输出，只对确实会变化的字段放宽匹配：

| 策略 | 适用场景 | 示例 |
| --- | --- | --- |
| 精确匹配 *（默认）* | 文本、数字和空白均应保持稳定 | `processed 3 files` |
| `(glob)` | 某个字段可为任意文本，但周围措辞需稳定 | `saved report-*.json (glob)` |
| `(regex)` | 动态字段须符合特定格式或取值集合 | `processed [0-9]+ files (regex)` |
| `(escaped)` | 固定输出含控制字符、尾随空白或看似测试语法 | `"ready> " (escaped) (no-eol)` |

建议：

- 能控制输入时，优先使用固定 fixture 而不是通配符。
- 避免对有意义的输出使用整行 `* (glob)` 或 `.* (regex)`，以免掩盖标签变更、空字段或错误信息；保留稳定的前缀与单位。
- 每条预期行只匹配**一整行**输出，模式永远不会跳过多余行或忽略末尾换行差异。

## 通过条件与退出码

无标记用例只有同时满足以下四项才会通过：

1. 管道退出码等于预期退出码（默认 `0`）。
2. 最终 stdout 的行数完全一致。
3. 每一行输出都满足对应的匹配规则。
4. 最后一行是否缺少 LF 与 `(no-eol)` 一致。

### 退出码标记 `[N]`

移除末尾空行分隔符后，若最后一行严格符合 `[N]`（可选 `-` 加 ASCII 数字；允许前导零；不允许 `+` 或空格），它就表示预期的有符号 32 位退出码：

- 超出 32 位整数范围的标记会报解析错误。
- 出现在更早位置的 `[N]` 形式文本按普通输出处理。
- 负状态码对应进程运行时报告的信号终止状态。
- 除远程包的 `255` 和 `-1` 外，所有非零退出码都可正常断言。

### 空输出、空行与 `(no-eol)` 对照

| 实际输出（JSON 表示） | 预期写法 |
| --- | --- |
| `""` | *（不写任何输出行）* |
| `"\n"` | `"" (escaped)` |
| `"hello\n"` | `hello` |
| `"hello"` | `hello (no-eol)` |
| `"hello\n\n"` | `hello` 后跟 `"" (escaped)` |

## 行尾注解后缀

注解是区分大小写的后缀，包含其前面的 ASCII 空格（后缀后再跟空格会使其失效）：

| 后缀 | 含义 |
| --- | --- |
| *（无）* | 整行精确比较，包括空格和制表符 |
| ` (escaped)` | 将前面文本解析为 JSON 字符串后精确比较 |
| ` (glob)` | 整行 glob 通配符匹配（见下文语法） |
| ` (regex)` | 整行正则匹配（见下文语法） |
| ` (no-eol)` | 要求该流最后一行末尾无 LF；位于其他匹配后缀之后 |

注解规则：

- 剥离可选的末尾 ` (no-eol)` 后，最多解析一个匹配后缀；例如 `"literal (glob)" (escaped)` 匹配字面量 `literal (glob)`。
- 未知的括号后缀（如 `(equal)`、`(foo)`）被视为普通文本：`hello (foo) (no-eol)` 匹配末尾无 LF 的 `hello (foo)`。
- 要按字面量匹配已知后缀或包含控制字符，使用 `(escaped)`；解码后的 `(escaped)` 字符串不能包含 LF（多行需拆成多行预期）。
- `(no-eol)` 只能写在每个流的最后一行，且不能用于精确空行（空输出直接省略输出行即可）。
- 不支持可选行、重复行或跳行注解。

### 转义示例（`tests/escaped.md`）

*（创建文件时不要复制外层四反引号 `markdown` 围栏。）*

````markdown
```mooncram
$ moonx ./output.mbtx special
"$ this is output" (escaped)
"[2]" (escaped)
"```" (escaped)
"\u001b[31mred\u001b[0m" (escaped)
"" (escaped)
final text (no-eol)
[3]
```
````

在 `demo/` 下运行 `mooncram check tests/escaped.md` 打印 `1 cases, 0 errors`，运行 `mooncram test tests/escaped.md` 打印 `1 cases, 0 failed, 0 errors`，均以 `0` 退出。

## Glob 与正则表达式语法

### Glob 规则

- 按 **Unicode 字符**（而非字节）匹配，不对 `/` 做特殊处理，也不做文件系统展开。
- `*` 匹配零个或多个字符，`?` 匹配任意单个字符。
- 字符集：`[abc]`、`[a-z]`、`[!a-z]`、`[^a-z]`（`!` 或 `^` 仅在开头表示取反）。
- `\` 转义紧随其后的字符（字符集内同样有效）。
- 字符集开头的 `]` 表示字面 `]`；不构成范围的 `-` 表示字面 `-`（如 `[]-]` 匹配 `]` 或 `-`）。
- 反向范围、空集合/未闭合集合和末尾悬空反斜杠都会报解析错误。

### 正则表达式规则

- 自动匹配**整行**，无需手动写 `^` 和 `$`。分支如 `foo|bar` 只匹配 `foo` 或 `bar`，不会匹配 `foox` 或 `xbar`。
- 正则语法由构建当前 `mooncram` 二进制时内嵌的正则引擎决定（升级本地 MoonBit 工具链不会改变已有 `mooncram` 可执行文件的正则能力）。
- 反斜杠直接书写即可（如 `\.`）。

| 预期行 | 匹配示例 | 含义 |
| --- | --- | --- |
| `item [0-9]+ (regex)` | `item 42` | 一个或多个 ASCII 数字 |
| `v[0-9]+\.[0-9]+\.[0-9]+ (regex)` | `v1.2.3` | 点分隔数字版本号 |
| `status: (ok\|error) (regex)` | `status: ok` 或 `status: error` | 分组与分支 |
| `colou?r (regex)` | `color` 或 `colour` | 可选字符 |
| `[A-Za-z_][A-Za-z0-9_]* (regex)` | `name_1` | ASCII 标识符 |
| `[[:digit:]]{2,4} (regex)` | `2026` | ASCII POSIX 字符类与有界重复 |

不支持的正则特性（可用 `mooncram check <file>` 静态校验模式）：

- 不支持 `\d`、`\s`、`\w` 及其大写简写，请改用 `[0-9]`、`[[:space:]]`、`[A-Za-z0-9_]`（POSIX 字符类按 ASCII 匹配）。
- 不支持前瞻断言、后顾断言和反向引用。

## `@STDOUT` 与 `@STDERR` 双流断言

在同一个用例中同时使用两个流标记，即可一次执行分别断言两条流。

**`tests/streams.md`** *（不要复制外层四反引号 `markdown` 围栏）*：

````markdown
```mooncram
$ moonx ./output.mbtx
@STDOUT
result
@STDERR (empty)

$ moonx ./output.mbtx --invalid
@STDOUT (ignore)
@STDERR
error: invalid argument
[2]
```
````

在 `demo/` 下运行 `mooncram check tests/streams.md` 打印 `2 cases, 0 errors`，运行 `mooncram test tests/streams.md` 打印 `2 cases, 0 failed, 0 errors`，均以 `0` 退出。

### 双流规则

- **必须成对出现**：`@STDOUT` 与 `@STDERR`（区分大小写）必须**各出现一次**，先后顺序任意。缺少配对、重复标记、首个标记前出现非空预期，或使用未知标记注解均报解析错误。
- **标记写法**：`@STDOUT` / `@STDERR`（普通区段），可选后接 ` (ignore)` 或 ` (empty)`。仅当精确的大写标记名后紧跟行尾、空格或制表符时才被识别（`@stdout`、`@STDOUTish` 均按普通输出处理）。要按字面量匹配标记行，请写 `"@STDOUT" (escaped)`。
- **区段语义**：
  - **普通区段**：支持精确/glob/regex/escaped 匹配，并各自独立处理最后一行的 `(no-eol)`；不写输出行时要求该流为空。
  - **`(ignore)`**：跳过内容断言（流仍会被捕获并校验 UTF-8），不接受输出行。
  - **`(empty)`**：要求零字节输出（哪怕只有一个 `\n` 也失败），不接受输出行。
- **分隔空行与退出码**：首个标记前以及各区段末尾的裸空行作为分隔符（需要断言末尾空行时写 `"" (escaped)`；普通区段*内部*后面还有输出行的裸空行属于实际输出）。末尾可选的 `[N]` 作用于整个用例。
- **数据来源**：`@STDOUT` 对应最后一段的 stdout；`@STDERR` 对应全部管道段按顺序拼接的 stderr（不比较两流交错顺序）。
