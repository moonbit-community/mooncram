# mooncram

[English](README.md)

**mooncram** 是一个面向 MoonBit 命令行程序与 `.mbtx` 脚本的 Markdown 测试框架。将命令与预期输出直接写在 Markdown 代码块里，并在旁边用自然语言说明意图，mooncram 就会自动验证你的 CLI 行为是否与文档保持一致。

mooncram 的设计受 [scrut](https://facebookincubator.github.io/scrut/docs/) 启发，支持本地可执行包、独立 `.mbtx` 脚本，以及 Mooncakes 上指定版本的远程工具。

## 为什么选择 mooncram？

单元测试验证函数逻辑，而命令行测试验证用户实际看到的一切——参数、标准输出、标准错误和退出码。

- **文档即测试**：测试用例就是普通的 `.md` 文件，可以像写教程一样把说明与示例放在一起。
- **专为 MoonBit 设计**：自动构建本地包与 `.mbtx` 脚本，构建输出与程序输出严格分离。
- **便捷的快照更新**：当程序行为有意变更时，可通过 `mooncram update` 预览并刷新预期输出。

## 安装

先安装 [MoonBit 工具链](https://www.moonbitlang.com/download/)，并将其 `bin` 目录加入 `PATH`。每次运行时，mooncram 会选中 `PATH` 中首个可执行的 `moon`，并按需使用同一安装目录下的 `moonrun` 与 `moonx`。

将 `mooncram` 安装为全局命令：

```sh
# 最新稳定版
moon install moonbit-community/mooncram

# 最新开发版源码
moon install https://github.com/moonbit-community/mooncram

# 验证安装
mooncram --help
```

也可以直接通过 `moonx` 运行 Wasm 版本：

```sh
# 最新稳定版
moonx moonbit-community/mooncram@latest --help

# 指定版本
moonx moonbit-community/mooncram@0.1.3 --help
```

下文统一使用已安装的 `mooncram` 命令。

## 快速开始

在同一目录下创建脚本与测试文档：

```text
tests/
├── hello.mbtx
└── hello.md
```

**`tests/hello.mbtx`**：

```mbt
---
import { "moonbitlang/core/builtin" }
---

fn main {
  println("Hello, MoonBit!")
}
```

**`tests/hello.md`**：

````markdown
# 问候语

脚本向使用者打招呼。

```mooncram
$ moonx ./hello.mbtx
Hello, MoonBit!
```
````

检查并运行测试：

```sh
mooncram check tests/hello.md
mooncram test tests/hello.md
```

### 测试块的基本规则

- 只有标记为 `mooncram` 的反引号围栏代码块会被执行（本 README 中的示例放在外层 `markdown` 围栏中，不会作为 README 自身的测试执行）。
- 以 `$ ` 开头的每一行开始一个新的测试用例。
- 命令下方的行是预期的 **stdout**。
- 未指定退出码时，默认预期退出码为 `0`。
- 程序默认在测试文档所在目录中运行，因此 `./hello.mbtx` 指向 `hello.md` 同级目录下的脚本。

## 支持运行的目标

所有命令都**不经过 Shell** 解析，且每个管道段在临时环境变量赋值之后都必须以 `moonx` 开头。

| 目标类型 | 示例 | 前提条件 | 运行后端 |
| --- | --- | --- | --- |
| 独立脚本 | `moonx ./hello.mbtx "Moon Bit"` | 已存在的 `.mbtx` 文件（相对于块工作目录或绝对路径） | 固定 Wasm |
| 本地可执行包 | `moonx user/acme/cmd/acme --version` | 在围栏上声明模块名（`mooncram user/acme`），并从包含该 `moon.mod` 的目录启动；包的 `moon.pkg` 须声明 `pkgtype(kind: "executable")`、`pkgtype = {"kind": "executable"}` 或 `options("is-main": true)` | 默认 Wasm；`--target native` 切换原生后端 |
| Mooncakes 远程工具 | `moonx moonbit-community/mooncram@0.0.3 --version` | 完整坐标 `user/module[/package]@version` 且必须为精确 SemVer 版本（拒绝 `latest` 与版本范围） | 固定 Wasm |

### 本地脚本

在 `moonx` 后传入 `.mbtx` 文件的相对或绝对路径。参数支持单引号、双引号和反斜杠转义。对于接受名字参数的脚本（例如将本仓库的 [`examples/hello.mbtx`](examples/hello.mbtx) 放在测试文档同级目录下）：

````markdown
```mooncram
$ moonx ./hello.mbtx "Moon Bit"
Hello, Moon Bit!
```
````

### 项目中的本地可执行包

在起始围栏的 `mooncram` 后写上 `moon.mod` 中的完整模块名。例如，`moon.mod` 声明了 `name = "user/acme"`，可执行包位于 `cmd/acme`：

````markdown
```mooncram user/acme
$ moonx user/acme/cmd/acme --version
acme 1.0.0
```
````

- 必须从直接包含 `moon.mod` 的目录启动 `mooncram`（不会向上搜索父目录）。
- 命令必须写出包含模块前缀的完整包名（可执行根包直接写 `moonx user/acme`）。
- 围栏上的模块声明仅对当前代码块生效。
- 本地包与脚本默认以 debug 模式构建。传入 `--target native` 可测试本地包的原生后端（需要 C 工具链）；传入 `--release` 可同时以 release 模式构建本地包和 `.mbtx` 脚本。
- 目标之后的所有参数（包括字面量 `--`）都会原样传给程序，目标之前不接受 `moonx` 选项。

### Mooncakes 远程工具

使用带精确 SemVer 版本的坐标即可直接调用：

````markdown
```mooncram
$ moonx moonbit-community/mooncram@0.0.3 --version
0.0.3
```
````

`moonx` 会自动下载并缓存远程包。即使指定了 `--target native` 或 `--release`，远程工具也始终以 Wasm 运行。

## 断言输出与退出码

### stdout、stderr 与退出码

默认情况下，mooncram 只匹配 **stdout** 并预期退出码为 `0`。要断言非零退出码，在用例最后一行写 `[N]`；要断言 **stderr**，必须同时写出 `@STDOUT` 和 `@STDERR` 两个标记（各一次）：

````markdown
```mooncram user/acme
$ moonx user/acme/cmd/acme --unknown
@STDOUT (empty)
@STDERR
error: unknown option --unknown
[2]
```
````

- 不带修饰的 `@STDOUT` / `@STDERR` 断言紧随其后的预期行。
- `(empty)` 要求该流零字节输出（哪怕只有一个换行符也会失败）。
- `(ignore)` 跳过该流的内容断言。
- 不写流标记时仅断言 stdout，但 stderr 仍会被捕获并在失败诊断中显示。
- 命令后不写任何预期行表示要求 stdout 为空；若只想断言退出码，可同时使用 `@STDOUT (ignore)` 与 `@STDERR (ignore)`。

### 灵活匹配与转义

默认逐行精确匹配（包括空格）。对于会变化的内容或特殊字符，可在行尾添加注解后缀：

````markdown
```mooncram user/acme
$ moonx user/acme/cmd/acme --version
acme * (glob)

$ moonx user/acme/cmd/acme --version
acme [0-9]+\.[0-9]+\.[0-9]+ (regex)
```
````

| 后缀 | 含义 |
| --- | --- |
| *(无)* | 整行精确匹配 |
| ` (glob)` | 整行通配符匹配（支持 `*`、`?`、`[a-z]`、`[!a-z]`） |
| ` (regex)` | 整行正则表达式匹配 |
| ` (escaped)` | 使用 JSON 字符串表示精确文本（如 `"a\tb"`） |
| ` (no-eol)` | 最后一行末尾没有换行符；可接在其他匹配后缀之后 |

实用提示：

- 当输出包含控制字符，或长得像测试语法时，使用 `(escaped)`：`"[2]" (escaped)`、`"$ output" (escaped)`、`"#cwd(output)" (escaped)`。
- 使用 `"" (escaped)` 断言空输出行（尤其是流末尾的空行）。
- 比较前会将 CRLF 规范化为 LF；捕获的输出必须是合法的 UTF-8。
- 能控制输入时优先使用固定 fixture 与精确匹配，仅对版本号、随机 ID 等动态字段放宽为模式匹配。

## 环境变量、工作目录与管道

### 临时环境变量

命令会继承当前环境。在命令前写 `NAME=value`，即可仅为该管道段及其构建设置临时变量：

```mbt
---
import { "moonbitlang/core/env" }
---

fn main {
  let name = @env.get_env_var("NAME").unwrap_or("World")
  println("Hello, \{name}!")
}
```

````markdown
```mooncram
$ NAME='Moon Bit' moonx ./environment.mbtx
Hello, Moon Bit!

$ NAME=World moonx ./environment.mbtx
Hello, World!
```
````

mooncram **不展开环境变量**：参数、赋值值、路径、`#cwd` 及预期输出中的 `$NAME` 与 `${NAME}` 都是普通文本。例如，`NAME=World moonx ./hello.mbtx "${NAME}"` 会在子进程环境中设置 `NAME=World`，同时把字面字符串 `${NAME}` 作为参数传给程序。

### 工作目录（`#cwd`）

用例默认在测试文档所在目录运行。如需切换目录，在代码块的第一条非空行写 `#cwd(路径)`：

````markdown
```mooncram
#cwd(../examples)
$ moonx ./hello.mbtx "Moon Bit"
Hello, Moon Bit!
```
````

- 路径相对于测试文档解析（也支持绝对路径），目录在运行该文档前必须已存在，且只作用于当前代码块。
- `#cwd(` 与最后一个 `)` 之间的全部内容都按原样保留——不去空格、不解析引号、不转义也不展开变量。包含空格的路径直接写 `#cwd(../fixtures with spaces)`，不要加引号。
- `#cwd` 不影响本地模块查找，模块始终从 `mooncram` 启动目录读取 `moon.mod`。
- 用例按文档顺序串行执行，没有沙箱或临时工作区隔离，前一个用例创建的文件对后续用例可见。

### 管道

用 `|` 连接脚本、本地包或远程工具，每一段都必须显式以 `moonx` 开头：

````markdown
```mooncram user/acme
$ moonx ./input.mbtx | moonx user/acme/cmd/acme --uppercase
HELLO, MOONBIT!
```
````

- 管道各段并发执行，首段的 stdin 立即收到 EOF。
- stdout 断言匹配**最后一段**的 stdout。
- 各段 stderr 分别捕获并按管道顺序拼接。
- 退出码遵循 **pipefail** 规则：取最右侧的非零退出码；全部成功时为 `0`。
- 不支持 `echo`、`cat`、`&&`、`;`、命令替换，也不支持 `2>&1`、`1>/dev/null` 等输出重定向。如需把这类文本作为参数传入，请用引号或反斜杠转义。

## 校验与更新测试

### 不运行程序直接校验（`check`）

```sh
mooncram check tests
```

`check` 会校验 Markdown 语法、预期格式、模块与 `#cwd` 声明以及本地目标解析，不会构建、下载工具或执行代码。（如果某个脚本由前面的用例动态生成，`check` 可能会报找不到文件，此时应使用 `test` 验证。）

### 更新预期输出（`update`）

当程序行为有意变更导致 `mooncram test` 报差异时，建议按“预览 → 应用 → 复测”的顺序操作：

```sh
mooncram update tests --dry-run
mooncram update tests
mooncram test tests
```

如果测试的是原生或 release 构建，三条命令请保持相同的 `--target`、`--release` 与 `--timeout-ms` 参数（例如 `--target native --release`）。

更新前请注意：

- **`--dry-run` 仍会运行程序**：它只是不改写 Markdown 文件，不会阻止程序产生副作用。
- **已通过的用例也会被规范化**：`update` 会保留仍然匹配的 `glob`/`regex` 模式与正文内容，但可能规范化冗余的 `(escaped)` 或围栏反引号长度，应用前请审阅完整差异。
- **文档内错误会阻止整篇更新**：解析、构建、超时或执行错误会取消该文档中的所有更新（包括其中已通过的用例），但不影响其他文档更新。

## 命令参考与 CI

```text
mooncram check [paths...] [--color auto|always|never]
mooncram test [paths...] [--target wasm|native] [--release] [--timeout-ms N] [--color auto|always|never]
mooncram update [paths...] [--target wasm|native] [--release] [--timeout-ms N] [--color auto|always|never] [--dry-run]
mooncram docs --list
mooncram docs <document-name>
mooncram --help
mooncram --version
```

### 核心 CLI 规则

- **路径与发现**：支持文件、目录或混用（默认 `.`）。目录会递归扫描 `.md` 文件，跳过隐藏条目、`_build` 和 `target`，且不跟随目录符号链接；结果去重并排序后依次运行。
- **选项与默认值**：默认 `--target wasm`、`--timeout-ms 60000`（单用例总期限，包含构建、远程下载、执行与输出捕获）、`--color auto`（存在 `NO_COLOR` 或 `TERM=dumb` 时自动关闭）。选项必须位于子命令之后（可在路径之前、之间或之后）；路径以 `-` 开头时在其前加 `--`。
- **错误诊断**：执行错误按可用字段输出上下文，包括源码位置、阶段、管道段、工具路径（如目标解析阶段尚未选定工具时省略）、工作目录与完整已捕获日志（未读到 EOF 的流标为 `partial`，非法 UTF-8 标为 `escaped bytes`）。
- **内嵌文档**：无需克隆仓库，运行 `mooncram docs --list` 即可浏览内嵌英文文档主题（如 `mooncram docs quickstart`、`recipes`、`troubleshooting`、`invocation`）。主题名区分大小写，不带 `.md` 后缀。

### 退出码与 CI 配置

在 CI 中安装工具链与 mooncram 后，运行 `mooncram test tests --color never`：

| 退出码 | 含义 |
| --- | --- |
| `0` | 命令成功完成（`docs`、`check`、`test` 全部通过，或 `update` / `update --dry-run` 无错误完成） |
| `1` | `test` 存在至少一个输出或退出码断言失败，且没有发生错误 |
| `2` | 参数无效、发生解析/构建/执行错误（优先级高于断言失败），或未找到任何测试用例 |

> CI 门禁务必使用 `mooncram test`，不要使用 `update --dry-run`——后者在无错误预览不匹配差异时仍会返回 `0`。此外，mooncram 自身的退出码与被测程序的预期 `[N]` 退出码相互独立。

## 文档索引

所有专题均提供英文与中文版本（英文版已内嵌至 CLI，可通过 `mooncram docs <主题名>` 直接阅读）：

| 主题 | 内容简介 |
| --- | --- |
| [`quickstart`](internal/docs/mdfiles/quickstart_CN.md) | 第一个测试、支持的目标类型、路径基准与 `check`/`test`/`update` 流程 |
| [`recipes`](internal/docs/mdfiles/recipes_CN.md) | 可直接运行的断言模板：stderr、退出码、模式匹配、环境变量、管道与 `(no-eol)` |
| [`troubleshooting`](internal/docs/mdfiles/troubleshooting_CN.md) | 排错步骤与常见症状速查表 |
| [`invocation`](internal/docs/mdfiles/invocation_CN.md) | 完整命令行语法、选项、默认值、`check` 与 `docs` 说明 |
| [`discovery`](internal/docs/mdfiles/discovery_CN.md) | 文件发现、过滤规则、符号链接处理与执行顺序 |
| [`markdown`](internal/docs/mdfiles/markdown_CN.md) | 围栏语法、本地模块声明、用例边界与远程包坐标 |
| [`commands`](internal/docs/mdfiles/commands_CN.md) | 无 Shell 命令语法、路径基准、`#cwd`、临时环境变量与目标解析 |
| [`execution`](internal/docs/mdfiles/execution_CN.md) | 工具链选择、后端与构建、管道并发、输出捕获与超时机制 |
| [`expectations`](internal/docs/mdfiles/expectations_CN.md) | 匹配策略、行注解、glob/regex 语法与 `@STDOUT`/`@STDERR` 双流断言 |
| [`reports`](internal/docs/mdfiles/reports_CN.md) | 解读 `FAIL` 差异、`ERROR` 诊断、已捕获日志与颜色规则 |
| [`updates`](internal/docs/mdfiles/updates_CN.md) | `update` 的生成、规范化与模式保留规则 |
| [`errors`](internal/docs/mdfiles/errors_CN.md) | 文档级错误隔离与安全原子替换机制 |
| [`summaries`](internal/docs/mdfiles/summaries_CN.md) | 汇总计数、`updated 0` 与进程退出码详解 |

也可以查看可直接运行的 [示例测试文档](examples/README.md)，或参考启发本项目的 [scrut 文档](https://facebookincubator.github.io/scrut/docs/)。

## 许可证

[Apache-2.0](LICENSE)
