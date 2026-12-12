# 常见断言的完整模板

本页提供一个自包含脚本和对应的测试文档，覆盖最常用的断言写法。直接复制两个文件即可运行，无需 `moon.mod`、额外 fixture 或外部依赖。

先确保已安装 `mooncram` 与完整的 MoonBit 工具链，并将工具链的 `bin` 目录加入 `PATH`。脚本使用同一工具链中的 `moon`、`moonrun` 及标准库异步运行时。

```text
demo/
└── tests/
    ├── demo.mbtx
    └── recipes.md
```

## 1. 测试脚本（`tests/demo.mbtx`）

```mbt
---
import {
  "moonbitlang/core/async",
  "moonbitlang/core/async/stdio",
  "moonbitlang/core/env",
}
---

async fn main {
  match @env.args().get(1).unwrap_or("hello") {
    "hello" => @stdio.stdout.text.write("Hello, MoonBit!\n")
    "fail" => {
      @stdio.stderr.text.write("error: invalid argument\n")
      @env.exit(2)
    }
    "warn" => {
      @stdio.stdout.text.write("progress\n")
      @stdio.stderr.text.write("warning: using default\n")
    }
    "version" => {
      let version = @env.get_env_var("DEMO_VERSION").unwrap_or("1.2.3")
      @stdio.stdout.text.write("version: \{version}\n")
    }
    "env" => {
      let name = @env.get_env_var("DEMO_NAME").unwrap_or("World")
      @stdio.stdout.text.write("Hello, \{name}!\n")
    }
    "copy" => @stdio.stdout.write(@stdio.stdin.read_all())
    "prompt" => @stdio.stdout.text.write("ready> ")
    _ => @env.exit(3)
  }
}
```

## 2. 测试文档（`tests/recipes.md`）

*（创建文件时不要复制外层四反引号 `markdown` 围栏。）*

````markdown
# CLI assertion examples

## Nonzero exit code, empty stdout and an exact error

```mooncram
$ moonx ./demo.mbtx fail
@STDOUT (empty)
@STDERR
error: invalid argument
[2]
```

## Assert stderr only

```mooncram
$ moonx ./demo.mbtx warn
@STDOUT (ignore)
@STDERR
warning: using default
```

## Require stderr to be empty

```mooncram
$ moonx ./demo.mbtx hello
@STDOUT
Hello, MoonBit!
@STDERR (empty)
```

## Match the changing field with a glob or regex

```mooncram
$ DEMO_VERSION=1.2.3 moonx ./demo.mbtx version
version: * (glob)

$ DEMO_VERSION=2.4.0 moonx ./demo.mbtx version
version: [0-9]+\.[0-9]+\.[0-9]+ (regex)
```

## Read a temporary environment variable

```mooncram
$ DEMO_NAME='Moon Bit' moonx ./demo.mbtx env
Hello, Moon Bit!
```

## Pipe one script's stdout into another's stdin

```mooncram
$ moonx ./demo.mbtx hello | moonx ./demo.mbtx copy
Hello, MoonBit!
```

## Assert a prompt without a final newline

```mooncram
$ moonx ./demo.mbtx prompt
"ready> " (escaped) (no-eol)
```
````

## 3. 运行模板

在 `demo/` 目录下执行：

```sh
mooncram check tests/recipes.md
mooncram test tests/recipes.md
```

- `check` 输出 `8 cases, 0 errors` 并以 `0` 退出。
- `test` 输出 `8 cases, 0 failed, 0 errors` 并以 `0` 退出（包括程序有意返回 `2` 的用例）。

## 4. 根据需求调整模板

- **成对的 `@STDOUT` 与 `@STDERR`**：只要断言 stderr，两个标记就必须同时出现。`(ignore)` 跳过该流的内容检查；`(empty)` 要求零字节输出（哪怕只有一个换行符也失败）。所有写法都会检查退出码，默认值为 `0`。
- **精确匹配 vs. glob vs. regex**：固定输出优先使用精确匹配；动态字段无格式要求时用 `(glob)`，需约束格式时用 `(regex)`。保留稳定的前缀（如 `version: `），避免用整行 `* (glob)`。每条模式只匹配一整行，不会跳过额外行。
- **临时环境变量**：前缀赋值（`DEMO_NAME=...`）仅作用于当前管道段及其构建，不影响后续用例。程序自行从环境读取变量；命令行参数里的 `$DEMO_NAME` 始终保持字面量。
- **管道**：每段都必须以 `moonx` 开头。stdout 断言匹配最后一段的 stdout；各段 stderr 按顺序拼接；退出码采用 pipefail（最右侧非零值，全成功为 `0`）。因为不支持 Shell 的 `cat`，这个自包含模板用脚本自带的 `copy` 模式读取 stdin。实际编写测试时，建议先在 [mooncakes.io](https://mooncakes.io) 上查找现成工具——`cli` 账号下有许多可用 `moonx`（指定精确 SemVer 版本）直接调用的 MoonBit CLI 程序（如 `cli/cat`、`cli/jq`、`cli/rg`），没有合适的再自己写 `.mbtx` 脚本。
- **提示符与行尾空格**：`(escaped)` 用 JSON 字符串清晰呈现尾随空格和控制字符，`(no-eol)` 要求末尾没有换行符；如果程序会打印换行，去掉 `(no-eol)` 即可。
