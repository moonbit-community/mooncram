# 快速入门：第一个 CLI 测试

mooncram 通过 Markdown 中的命令和预期输出来测试 MoonBit 命令行程序。

## 支持的目标类型

| 目标类型 | `mooncram` 块内的命令 | 前提条件 | 运行后端 |
| --- | --- | --- | --- |
| 独立脚本 | `moonx ./hello.mbtx` | 已存在的 `.mbtx` 文件（相对于块工作目录或绝对路径），无需模块声明。 | 固定 Wasm |
| 本地可执行包 | `moonx user/acme/cmd/tool` | 围栏头部写 `mooncram user/acme`，并从 `moon.mod` 精确声明该 `name` 的目录启动；包的 `moon.pkg` 须声明 `pkgtype(kind: "executable")`、`pkgtype = {"kind": "executable"}` 或 `options("is-main": true)`。 | 默认 Wasm；`--target native` 切换原生后端 |
| 远程可执行包 | `moonx user/tool[/package]@1.2.3` | Mooncakes 上已发布的可执行包及精确 SemVer 版本，由 `moonx` 下载并缓存，无需模块声明。 | 固定 Wasm |

重要命令规则：

- 不支持任意二进制文件、`.mbt` 文件或 `echo`、`cat` 等普通 Shell 命令。
- 每个管道段（在临时环境变量赋值之后）都必须以 `moonx` 开头。
- 命令**不经过 Shell**：不展开环境变量、通配符或 `~`，也不支持重定向。

> **提示——优先查找 Mooncakes 现成 CLI**：由于不支持直接调用普通 Shell 工具，需要辅助命令行工具（如准备数据、管道处理或过滤输出）时，建议先在 [mooncakes.io](https://mooncakes.io) 上查找现成工具。Mooncakes 的 `cli` 账号下提供了许多 MoonBit CLI 程序（例如 `cli/cat`、`cli/jq`、`cli/rg`），都可以直接通过 `moonx` 指定精确 SemVer 版本调用；只有在找不到合适的现成工具时，再自己编写 `.mbtx` 脚本。

## 运行前的核心规则

- **默认断言**：默认只检查 **stdout** 和退出码 `0`。要断言 **stderr**，必须同时使用 `@STDOUT` 和 `@STDERR` 标记。
- **路径基准**：本地模块直接读取启动目录中的 `moon.mod`（不向上搜索父目录）。脚本路径和相对文件参数以块工作目录为基准（默认为规范文档的父目录，或由 `#cwd` 指定）；`#cwd` 不改变模块查找位置。
- **无沙箱隔离**：`test`、`update` 和 `update --dry-run` 都会以当前用户权限直接运行代码。dry-run 仅跳过改写 Markdown，程序本身仍可能产生文件副作用；只校验不执行请使用 `check`。
- **单用例超时**：默认 `60000` 毫秒的期限覆盖单个用例的工具链解析、构建、远程获取、执行和输出捕获全过程。

## 第一步：创建脚本与测试文档

先确保已安装 `mooncram` 和完整的 MoonBit 工具链，并将工具链的 `bin` 目录加入 `PATH`。本示例不依赖仓库副本、`moon.mod` 或任何外部依赖。

在任意目录下创建以下两个文件：

```text
demo/
└── tests/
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

**`tests/hello.md`** *（创建文件时不要复制外层四反引号 `markdown` 围栏）*：

````markdown
# Greeting

The script greets the user.

```mooncram
$ moonx ./hello.mbtx
Hello, MoonBit!
```
````

mooncram 对该文档的解析规则：

- 只有语言标记为 `mooncram` 的反引号围栏代码块会执行。
- `$ ` 行开启一个新的测试用例，下方各行为预期的 stdout。
- 未显式标注退出码时，默认预期为 `0`。
- 未同时使用 `@STDOUT` 和 `@STDERR` 标记时，不对 stderr 做断言。

## 第二步：检查并运行

在 `demo/` 目录下运行：

```sh
mooncram check tests/hello.md
mooncram test tests/hello.md
```

两条命令均以 `0` 退出，输出如下：

- `check`：

  ```text
  1 cases, 0 errors
  ```

- `test`：

  ```text
  1 cases, 0 failed, 0 errors
  ```

要点说明：

- 通过的用例不会打印单条报告，只输出末尾汇总行。
- 命令行参数 `tests/hello.md` 相对于启动目录（`demo`）解析，而文档内的 `./hello.mbtx` 相对于文档所在目录（`demo/tests`）解析。
- `check` 只校验语法与当前存在的目标，不编译也不运行程序。（若某脚本由前面用例动态生成，`check` 可能会报找不到文件，此时需用 `test` 验证。）
- mooncram 自身的退出码与被测程序的退出码相互独立：程序返回 `2` 可以通过以 `[2]` 结尾的用例，全部用例通过时 `mooncram test` 返回 `0`（仅有断言失败时返回 `1`，发生错误或未找到用例时返回 `2`）。

## 第三步：处理预期变化

当程序输出发生变化时：

- **非预期变更**：修复程序并重新运行 `mooncram test`。
- **有意变更**：按“预览 → 审阅 → 应用 → 复测”的流程刷新预期：

```sh
mooncram update tests/hello.md --dry-run
mooncram update tests/hello.md
mooncram test tests/hello.md
```

更新时请牢记三条规则：

1. **已通过的用例也会被处理**：`update` 会重新渲染文档中的每个用例，可能规范化冗余转义或围栏长度，务必审阅完整差异。
2. **错误会阻止整份文档更新**：文档内任意用例发生执行错误，都会取消该文档的所有预期更新和 dry-run 差异（其他文档仍可正常更新）。
3. **最终以 `test` 为准**：`update --dry-run` 打印 `FAIL` 时仍可能返回 `0`（仅代表预览无错误完成）。CI 必须使用 `test`，且在 `update --dry-run`、`update`、`test` 中保持相同的 `--target`、`--release` 和 `--timeout-ms` 选项。
