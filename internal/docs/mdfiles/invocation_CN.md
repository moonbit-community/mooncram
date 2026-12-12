# 调用方式与命令行解析

## 命令语法

```text
mooncram check [paths...] [--color auto|always|never]
mooncram test [options] [paths...] [options]
mooncram update [options] [paths...] [options] [--dry-run]
mooncram docs --list
mooncram docs <document-name>
mooncram (-h | --help)
mooncram (-V | --version)
mooncram help [check|test|update|docs]
mooncram (check | test | update | docs) (-h | --help)
```

在仓库源码目录中直接运行：

```sh
moon run . -- check examples/README.md
moon run . -- test examples/README.md
moon run . -- update examples --dry-run
```

第一个 `--` 用于分隔 `moon` 与 `mooncram` 的参数；在子命令之后还可以再写一个 `--`，用于终止 `mooncram` 自身的选项解析。

## 子命令一览

| 子命令 | 行为 |
| --- | --- |
| `check` | 校验 Markdown 语法、声明、预期与本地目标解析，不构建也不运行程序。 |
| `test` | 构建并执行用例，将捕获的输出与退出码和预期结果比对。 |
| `update` | 执行用例，并按实际结果原地更新和规范化预期（包括已通过的用例）。 |
| `update --dry-run` | 执行用例并打印拟议的文档差异，不改写 Markdown 文件。 |
| `docs --list` | 列出所有内嵌文档主题及摘要。 |
| `docs <document-name>` | 向 stdout 打印对应主题的内嵌英文 Markdown 文档。 |
| `help`、`-h`、`--help` | 向 stdout 打印帮助信息并以 `0` 退出，不扫描文件或执行用例。 |
| `-V`、`--version` | 仅顶层可用：向 stdout 打印版本号及换行符并以 `0` 退出。 |

注意事项：

- 除顶层帮助或版本查询外，必须显式提供子命令（不带参数直接运行会报参数错误，不会默认执行 `test`）。
- `-V` / `--version` 仅在顶层有效（例如 `mooncram test --version` 会报错）。
- `test`、`update` 和 `update --dry-run` 均以当前用户权限直接执行程序，没有沙箱隔离。dry-run 只跳过写入 Markdown，不会阻止程序产生副作用。
- CI 必须使用 `test`：`update --dry-run` 即使发现不匹配，无错误时仍会返回 `0`。

## 选项与默认值

| 选项 | 适用子命令 | 默认值 | 可接受的值与作用 |
| --- | --- | --- | --- |
| `--target VALUE` | `test`、`update` | `wasm` | 仅限 `wasm` 或 `native`。为本地包选择后端；脚本与远程包固定使用 Wasm。 |
| `--release` | `test`、`update` | 关闭（debug） | 以 release 模式构建本地包和 `.mbtx` 脚本，不带参数值。远程构建仍由 `moonx` 管理。 |
| `--timeout-ms N` | `test`、`update` | `60000` | 正有符号 32 位整数（`1..2147483647`，仅 ASCII 数字；允许前导零，拒绝正负号/空格/小数）。单用例共享该期限，覆盖工具链解析、构建、远程获取、执行与输出捕获。 |
| `--color VALUE` | `check`、`test`、`update` | `auto` | 仅限 `auto`、`always` 或 `never`，控制 mooncram 报告着色。 |
| `--dry-run` | 仅 `update` | 关闭 | 打印拟议文档差异，不覆盖原文件，不带参数值。 |

### 选项位置与约束

- 选项和开关必须写在对应子命令之后，可以出现在 `paths` 之前、之间或之后。
- 带值选项同时支持 `--name value` 和 `--name=value`，没有短别名，且**不允许重复**（重复指定会报错而非覆盖）。
- 布尔开关（`--dry-run`、`--release`）重复传入时保持启用。
- 将用例选项放在子命令之前，或用于不支持的子命令（如对 `check`/`docs` 传 `--target`，或对 `test` 传 `--dry-run`），都会以 `2` 退出。
- 未知选项、缺少参数值或无效值均以 `2` 退出。

### 路径与 `--`

`check`、`test` 和 `update` 接受零个或多个 `paths`（省略时默认为 `.`）。在子命令后使用 `--`，可将其后所有参数都视为路径（包括以 `-` 开头的文件名）：

```sh
mooncram test --target native docs README.md --color never
mooncram test docs --target native --release
mooncram update docs --target native --release --dry-run
mooncram test -- -example.md
```

mooncram 自身不展开路径通配符（若发生通配符展开，是由启动它的 Shell 提前完成的）。Markdown 围栏只声明本地模块名；目标后端、构建模式和超时均由 CLI 选项控制。

## 内嵌文档（`docs`）

无需克隆仓库，即可通过 `docs` 查阅内嵌英文参考文档：

```sh
mooncram docs --list
mooncram docs quickstart
mooncram docs recipes
mooncram docs troubleshooting
mooncram docs invocation
```

- `--list` 列出全部主题名称与一行摘要。
- `mooncram docs <name>` 将该主题的 Markdown 原文输出到 stdout（无着色、无汇总行）。
- 主题名区分大小写，不能带 `.md` 后缀或路径。
- `--list` 与单个主题名二选一；不传参数或传 `-h`/`--help` 时打印帮助。
- `docs` 不接受用例选项（`--target`、`--release`、`--timeout-ms`、`--color`），不读写项目文件也不启动工具链，成功退出 `0`，未知名称或无效参数退出 `2`。

## 静态校验（`check`）

`check` 与 `test`/`update` 共享文件发现、Markdown 解析、命令与预期校验，以及文档级的模块和 `#cwd` 声明校验（包含仅含配置的围栏），然后基于当前文件系统逐段解析每个管道目标：

- 检查 `.mbtx` 脚本文件是否存在。
- 检查本地可执行包名、`moon.pkg` 配置与模块边界。
- 校验远程坐标的精确 SemVer 格式。

`check` **不会**做的事情：

- 不解析 MoonBit 工具链、不编译代码、不下载依赖、不检查远程包是否存在于注册表、不启动子进程、不设用例超时，也不修改任何文件。
- 如果后一个用例依赖前一个用例动态生成的脚本，`check` 可能会报找不到文件（`test` 和 `update` 在运行时按顺序解析目标，支持该用法）。

错误处理与汇总：

- 文档解析或声明校验失败计为 `1` 次文档错误，并跳过该文档中的所有用例。
- 目标解析失败计为当前用例 `1` 次错误，跳过该用例剩余管道段，继续检查后续用例和文件。
- 汇总格式为 `N cases, E errors`。若总用例数和错误数均为 `0`，则向 stderr 输出 `ERROR no mooncram cases found`，不打印汇总并以 `2` 退出。
