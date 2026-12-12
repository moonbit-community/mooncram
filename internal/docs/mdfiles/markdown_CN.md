# Markdown 识别与用例边界

文档按 UTF-8 读取，解码失败会作为文档错误报告。

## 哪些代码块会被识别为测试

满足以下全部条件的围栏代码块才会被 mooncram 执行：

- **仅限反引号围栏**：起始围栏必须至少包含三个反引号（合法的更长反引号围栏同样有效）。波浪号围栏（`~~~`）和缩进代码块会被静默忽略。
- **精确语言标记**：info string 的语言标记（首个以空白分隔的词）必须精确为小写 `mooncram`（区分大小写，例如 `mooncram_extra` 会被忽略）。其他语言的代码块，以及嵌套在更大示例代码块内的看似围栏文本都会被静默忽略。
- **可选模块声明**：可在 `mooncram` 后加空白和一个模块名（如 `mooncram user/foo`）。声明仅对当前围栏生效；多余词或非法模块名会在围栏起始行报解析错误。
- **合法模块/包名规则**：由非空的 `/` 分隔组件构成，仅允许 ASCII 字母、数字、`_`、`-` 和 `.`，禁止 `.` 与 `..` 组件。
- **必须闭合且非空**：每个识别到的围栏都必须闭合，且至少包含一条 `$ ` 命令或一个 `#cwd(...)` 声明。未闭合或为空的 `mooncram` 块会报文档解析错误。
- **支持 Markdown 容器**：引用块和列表内的 `mooncram` 围栏均可正常使用；解析行内容之前会自动剥离容器前缀和 Markdown 围栏缩进。

## 完整的本地示例

先安装 `mooncram` 与完整的 MoonBit 工具链，并将工具链的 `bin` 目录加入 `PATH`。在新建的 `demo/` 目录下创建以下文件（无需仓库副本或外部依赖）：

```text
demo/
├── moon.mod
├── cmd/main/
│   ├── moon.pkg
│   └── main.mbt
└── tests/
    ├── hello.mbtx
    └── cases.md
```

**`moon.mod`**：

```text
name = "user/foo"
```

**`cmd/main/moon.pkg`**：

```text
import { "moonbitlang/core/env" }

pkgtype(kind: "executable")
```

**`cmd/main/main.mbt`**：

```mbt
fn main {
  if @env.args().get(1) is Some("--version") {
    println("my-cli 1.0.0")
  } else {
    println("my-cli")
  }
}
```

**`tests/hello.mbtx`**：

```mbt
---
import { "moonbitlang/core/env" }
---

fn main {
  let name = @env.args().get(1).unwrap_or("World")
  println("Hello, \{name}!")
}
```

**`tests/cases.md`** *（创建文件时不要复制外层四反引号 `markdown` 围栏）*：

````markdown
```mooncram user/foo
$ moonx ./hello.mbtx "Moon Bit"
Hello, Moon Bit!

$ moonx user/foo/cmd/main --version
my-cli 1.0.0
```
````

在 `demo/` 目录下运行：

```sh
mooncram check tests/cases.md
mooncram test tests/cases.md
```

`check` 打印 `2 cases, 0 errors`，`test` 打印 `2 cases, 0 failed, 0 errors`，两者均以 `0` 退出。`./hello.mbtx` 相对于 `demo/tests/` 解析，而 `user/foo` 因为启动目录是 `demo/` 而读取 `demo/moon.mod`。

## 用例边界

在解析后的 `mooncram` 代码块内：

- **工作目录声明**：以 `#cwd(` 开头的行开始工作目录声明（并结束前一个预期区间），它必须是块内的第一条非空逻辑行。
- **命令起始行**：以 `$ ` 开头的行开始一条新命令与新用例。单独的 `$` 也会被识别为命令起始行并因命令为空报错（`$` 后仅跟制表符不算 `$ ` 前缀）。
- **首条命令之前**：仅允许完全空白的行和至多一条合法的 `#cwd(...)` 声明，其他内容均报解析错误。
- **预期输出行**：从命令之后到下一条命令、`#cwd(...)` 声明或闭合围栏之间的所有行均属于该用例的预期，但区间末尾完全空白的行除外。
- **分隔空行 vs. 输出空行**：用例区间末尾的完全空行会被剥离作为视觉分隔符；区间*内部*的空行属于实际输出行；只包含空格或制表符的行不作为空行分隔符。
- **仅支持单行命令**：不支持多行续行、块内注释或单独的 setup/teardown 语法。

> 如果程序输出以 `$ ` 或 `#cwd(` 开头，请写成 JSON 字符串加 `(escaped)`，避免被识别为测试语法。

在执行文档中的任何用例之前，会先完整解析整篇文档。只要存在一处解析错误，该文档的所有用例（包括错误位置之前的用例）都不会执行，后续文档仍会继续处理。诊断中的行号均为原始 Markdown 文件从 1 开始的行号。

## 远程包坐标

在测试围栏中可直接使用 `$ moonx user/module[/package]@version <参数...>` 调用 Mooncakes 上发布的工具：

````markdown
```mooncram
$ moonx moonbit-community/mooncram@0.0.3 --version
0.0.3
```
````

坐标规则：

- **路径部分**：至少包含两个非空的 `/` 分隔组件，字符规则与模块/包名一致。
- **精确 SemVer 版本**：必须为 `MAJOR.MINOR.PATCH`，可选追加 `-prerelease` 和/或 `+build`。
  - 主/次/修订号以及纯数字预发布标识不能有前导零；构建标识允许前导零。
  - 标识仅含 ASCII 字母、数字和连字符，以 `.` 分隔且不能有空段。
  - 目标解析时会拒绝 `latest`、版本范围、通配符及格式错误的版本。
- **与本地模块相互独立**：远程坐标不需要围栏上的模块声明。以 `.mbtx` 结尾的目标始终优先按独立脚本解析（即使文件名包含 `@`），其余不含 `@` 的无版本目标按本地包处理。`check` 只校验坐标格式，不会访问远程注册表。
