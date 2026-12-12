# 计数、汇总与进程退出状态

## mooncram 进程退出码

以下退出码属于 **mooncram 自身**，与被测程序的预期 `[N]` 退出码相互独立（例如被测程序返回 `2` 并通过 `[2]` 断言时，`mooncram test` 返回 `0`）。

| 退出码 | 触发条件 |
| --- | --- |
| `0` | 帮助、`--version` 或 `docs` 成功；`check` 校验 ≥1 个用例且 0 错误；`test` 运行 ≥1 个用例且 0 错误、0 失败；或 `update` / `update --dry-run` 以 0 错误完成（无论是否出现不匹配）。 |
| `1` | `test` 存在 ≥1 个断言不匹配，且 0 错误。 |
| `2` | 参数错误、文件发现失败、记录了任意文档或用例错误，或未找到任何用例。 |

> **CI 务必使用 `test`。** `update --dry-run` 即使打印 `FAIL` 并提出修改，只要无错误仍会返回 `0`。错误优先级始终高于断言失败。

## 汇总行格式

处理完所有已发现文档后，mooncram 向 **stdout** 打印一行汇总：

| 子命令 | 格式 | 示例 |
| --- | --- | --- |
| `check` | `<total> cases, <errors> errors` | `3 cases, 0 errors` |
| `test` | `<total> cases, <failed> failed, <errors> errors` | `3 cases, 1 failed, 0 errors` |
| `update` | `<total> cases, updated <updated>, <errors> errors` | `3 cases, updated 1, 0 errors` |
| `update --dry-run` | `<total> cases, would update <updated>, <errors> errors` | `3 cases, would update 1, 0 errors` |

## 计数含义

| 计数项 | 含义 |
| --- | --- |
| `total` | 尝试检查或执行的用例总数（处理每个用例前递增）。包含目标解析或执行错误的用例；不包含 `#cwd` 声明，也不包含解析或声明校验失败文档中的用例。 |
| `failed` | 正常执行完成但输出或退出码不匹配的用例数。执行错误另计入 `errors`。仅在 `test` 汇总中显示。 |
| `errors` | 单用例目标解析/执行错误与文档读取、解析、声明校验、更新错误之和。一次文档解析或声明校验失败计为 `1` 次错误。 |
| `updated` | 已成功写入（或可生成 dry-run 差异）的变更用例数，包含纯规范化及共享围栏反引号变化波及的所有用例。每个用例至多计一次，不按行数计。 |

## 边界说明

- **为何 `update` 打印了 `FAIL` 却显示 `updated 0`**：被后续执行错误抑制的文档以及写入失败的文档不会计入 `updated`。
- **零用例但存在文档错误**：若文档解析失败导致未尝试任何用例，仍会打印汇总行（如 `check` 的 `0 cases, 1 errors` 或 `test` 的 `0 cases, 0 failed, 1 errors`）并以 `2` 退出。
- **不打印汇总行的情形**：参数或文件发现失败、帮助/版本、`docs`，以及 `total == 0 && errors == 0` 的无用例分支（输出 `ERROR no mooncram cases found` 并以 `2` 退出）。
