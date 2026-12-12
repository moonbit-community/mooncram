# mooncram

[中文](README_CN.md)

**mooncram** is a Markdown-based CLI testing toolkit built for MoonBit executable packages and `.mbtx` scripts. Write a command and its expected output inside a Markdown code block, explain the intent in plain prose beside it, and let mooncram verify that your CLI behaves as documented.

Inspired by [scrut](https://facebookincubator.github.io/scrut/docs/), mooncram supports local MoonBit packages, standalone `.mbtx` scripts, and version-pinned tools from Mooncakes.

## Why mooncram?

Unit tests verify internal functions; CLI tests verify what users actually experience—arguments, stdout, stderr, and exit codes.

- **Readable documentation as tests**: Keep explanations and runnable examples in ordinary `.md` files.
- **Purpose-built for MoonBit**: Automatically builds local packages and `.mbtx` scripts before running them, keeping build output separate from program output.
- **Easy snapshot updates**: When CLI behavior changes intentionally, preview and refresh expected outputs with `mooncram update`.

## Installation

Install the [MoonBit toolchain](https://www.moonbitlang.com/download/) first and add its `bin` directory to `PATH`. On each run, mooncram selects the first executable `moon` on `PATH` and uses `moonrun` and `moonx` from that same installation as needed.

Install `mooncram` globally:

```sh
# Latest stable release
moon install moonbit-community/mooncram

# Latest development source
moon install https://github.com/moonbit-community/mooncram

# Verify installation
mooncram --help
```

Or run the Wasm build directly with `moonx`:

```sh
# Latest stable release
moonx moonbit-community/mooncram@latest --help

# Specific version
moonx moonbit-community/mooncram@0.1.3 --help
```

The examples below assume the installed `mooncram` command.

## Quick start

Create a `.mbtx` script and a Markdown test file in the same directory:

```text
tests/
├── hello.mbtx
└── hello.md
```

**`tests/hello.mbtx`**:

```mbt
---
import { "moonbitlang/core/builtin" }
---

fn main {
  println("Hello, MoonBit!")
}
```

**`tests/hello.md`**:

````markdown
# Greeting

The script greets the user.

```mooncram
$ moonx ./hello.mbtx
Hello, MoonBit!
```
````

Validate and run the test:

```sh
mooncram check tests/hello.md
mooncram test tests/hello.md
```

### How a test block works

- Only backtick fenced blocks labeled `mooncram` are executed. (Examples in this README are wrapped inside outer `markdown` fences so they are not executed as README tests.)
- Each line starting with `$ ` begins a new test case.
- Lines after the command are the expected **stdout**.
- The expected exit code defaults to `0` unless specified at the end of the case.
- Programs run in the test document's directory by default, so `./hello.mbtx` refers to the file beside `hello.md`.

## What you can run

Every command runs **without a shell** and must start with `moonx` (after any temporary environment variable assignments).

| Target | Example | Requirements | Backend |
| --- | --- | --- | --- |
| Standalone script | `moonx ./hello.mbtx "Moon Bit"` | Existing `.mbtx` file (relative to the block's working directory or absolute). | Always Wasm |
| Local executable package | `moonx user/acme/cmd/acme --version` | Declare the module on the fence (`mooncram user/acme`) and run from the directory containing that `moon.mod`. Package `moon.pkg` must declare `pkgtype(kind: "executable")`, `pkgtype = {"kind": "executable"}`, or `options("is-main": true)`. | Wasm by default; `--target native` for native |
| Remote Mooncakes tool | `moonx moonbit-community/mooncram@0.0.3 --version` | Full coordinate `user/module[/package]@version` with an exact SemVer version (`latest` and ranges are rejected). | Always Wasm |

### Local scripts

Pass a relative or absolute path to a `.mbtx` file after `moonx`. Arguments support single quotes, double quotes, and backslash escapes. For a script that accepts a name argument—such as this repository's [`examples/hello.mbtx`](examples/hello.mbtx) placed beside the test document:

````markdown
```mooncram
$ moonx ./hello.mbtx "Moon Bit"
Hello, Moon Bit!
```
````

### Local packages in your project

Add your module name from `moon.mod` to the opening fence. For example, if `moon.mod` declares `name = "user/acme"` and an executable package lives at `cmd/acme`:

````markdown
```mooncram user/acme
$ moonx user/acme/cmd/acme --version
acme 1.0.0
```
````

- Launch `mooncram` from the directory directly containing `moon.mod` (mooncram does not search parent directories).
- Use the full package name including the module prefix (`moonx user/acme` for an executable root package).
- The module declaration applies only to that fence.
- Local packages and scripts build in debug mode by default. Pass `--target native` to test native local packages (requires a C toolchain), and `--release` to test release builds for both local packages and `.mbtx` scripts.
- All arguments after the target—including a literal `--`—are forwarded directly to your program. mooncram does not accept `moonx` options before the target.

### Tools from Mooncakes

Run any published executable directly with an exact SemVer coordinate:

````markdown
```mooncram
$ moonx moonbit-community/mooncram@0.0.3 --version
0.0.3
```
````

`moonx` fetches and caches remote packages automatically. Remote tools always use Wasm, even when `--target native` or `--release` is passed.

## Asserting output and exit codes

### Stdout, stderr, and exit status

By default, mooncram checks **stdout** and expects exit code `0`. To test a nonzero exit code, put `[N]` on the last line of the case. To check **stderr**, include both `@STDOUT` and `@STDERR` markers once each:

````markdown
```mooncram user/acme
$ moonx user/acme/cmd/acme --unknown
@STDOUT (empty)
@STDERR
error: unknown option --unknown
[2]
```
````

- `@STDOUT` / `@STDERR` without a qualifier assert the lines that follow.
- `(empty)` requires zero bytes of output (even a single newline fails).
- `(ignore)` skips asserting that stream's content.
- Without stream markers, only stdout is matched; stderr is still captured and shown in failure reports.
- A command with no expected lines requires empty stdout. To assert only the exit code, use `@STDOUT (ignore)` together with `@STDERR (ignore)`.

### Line matchers and escaping

Lines match literally by default, including whitespace. Add a suffix when output varies or contains special characters:

````markdown
```mooncram user/acme
$ moonx user/acme/cmd/acme --version
acme * (glob)

$ moonx user/acme/cmd/acme --version
acme [0-9]+\.[0-9]+\.[0-9]+ (regex)
```
````

| Suffix | Behavior |
| --- | --- |
| *(none)* | Exact whole-line match |
| ` (glob)` | Whole-line wildcard match (`*`, `?`, `[a-z]`, `[!a-z]`) |
| ` (regex)` | Whole-line regular expression match |
| ` (escaped)` | Exact line written as a JSON string (e.g. `"a\tb"`) |
| ` (no-eol)` | Last output line has no trailing newline; can follow any matcher suffix |

Tips for tricky lines:

- Use `(escaped)` for control characters or lines that look like mooncram syntax: `"[2]" (escaped)`, `"$ output" (escaped)`, `"#cwd(output)" (escaped)`.
- Use `"" (escaped)` to assert an empty output line, especially at the end of a stream.
- CRLF is normalized to LF before comparison; captured output must be valid UTF-8.
- Prefer fixed fixture inputs and exact output where possible, reserving patterns for genuinely dynamic values like IDs or versions.

## Environment, working directory, and pipelines

### Temporary environment variables

Commands inherit your current environment. Prefix a command with `NAME=value` to override variables for that single pipeline segment (and its build):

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

mooncram **does not expand environment variables**: `$NAME` and `${NAME}` stay literal everywhere (arguments, assignment values, paths, `#cwd`, and expected output). For example, `NAME=World moonx ./hello.mbtx "${NAME}"` sets `NAME=World` in the child environment while passing the literal string `${NAME}` as an argument.

### Working directory (`#cwd`)

Cases run in the test document's directory by default. To switch directories for a block, place `#cwd(path)` on the first nonempty line of the fence:

````markdown
```mooncram
#cwd(../examples)
$ moonx ./hello.mbtx "Moon Bit"
Hello, Moon Bit!
```
````

- The path is resolved relative to the test document (or as an absolute path), must already exist before the document runs, and applies only to that block.
- Everything between `#cwd(` and the final `)` is taken literally—no trimming, quoting, escaping, or variable expansion. Write `#cwd(../fixtures with spaces)` directly without quotes.
- `#cwd` does not change local module lookup, which always uses the directory where `mooncram` was launched.
- Cases run in document order without a sandbox or temporary workspace, so files created by one case remain visible to later cases.

### Pipelines

Connect scripts, local packages, and remote tools with `|`. Every segment must start with `moonx`:

````markdown
```mooncram user/acme
$ moonx ./input.mbtx | moonx user/acme/cmd/acme --uppercase
HELLO, MOONBIT!
```
````

- Segments run concurrently; the first segment receives immediate EOF on stdin.
- Stdout assertions match the **last** segment's stdout.
- Stderr from all segments is captured separately and concatenated in pipeline order.
- Exit status uses **pipefail**: the rightmost nonzero exit code, or `0` if every segment succeeds.
- Shell features—such as `echo`, `cat`, `&&`, `;`, command substitution, and redirections like `2>&1` or `1>/dev/null`—are unsupported. Quote or escape redirection-like strings to pass them as plain arguments.

## Checking and updating tests

### Validate without running (`check`)

```sh
mooncram check tests
```

`check` validates Markdown syntax, expectations, declarations, and local target resolution without building, fetching remote tools, or executing programs. (If a script is generated by an earlier case, `check` may report it missing; use `test` to verify it.)

### Refresh expectations (`update`)

When an intentional change causes `mooncram test` to report a diff, preview, apply, and re-verify:

```sh
mooncram update tests --dry-run
mooncram update tests
mooncram test tests
```

Pass the same `--target`, `--release`, and `--timeout-ms` options across all three commands (for example, `--target native --release`).

Keep in mind before updating:

- **`--dry-run` still runs your programs**: it only skips modifying Markdown files, not program side effects.
- **Passing cases are normalized too**: `update` preserves matching `glob`/`regex` patterns and surrounding prose, but may normalize redundant escaping or fence backtick lengths. Always review the full diff.
- **Errors block document updates**: a parse, build, timeout, or execution error prevents updating any case in that document, while other documents can still update.

## Command reference and CI

```text
mooncram check [paths...] [--color auto|always|never]
mooncram test [paths...] [--target wasm|native] [--release] [--timeout-ms N] [--color auto|always|never]
mooncram update [paths...] [--target wasm|native] [--release] [--timeout-ms N] [--color auto|always|never] [--dry-run]
mooncram docs --list
mooncram docs <document-name>
mooncram --help
mooncram --version
```

### Key CLI rules

- **Paths & discovery**: Pass files, directories, or both (defaults to `.`). Directories are scanned recursively for `.md` files, skipping hidden entries, `_build`, and `target`, without following directory symlinks. Files are deduplicated and sorted before execution.
- **Options**: Defaults are `--target wasm`, `--timeout-ms 60000` (per case, including build, remote fetch, execution, and capture), and `--color auto` (disabled by `NO_COLOR` or `TERM=dumb`). Place options after the subcommand (before, between, or after paths). Put `--` before paths starting with `-`.
- **Diagnostics**: Execution errors print available context—such as source location, phase, pipeline segment, tool (omitted when resolution fails before a tool is chosen), working directory, and full captured output (marking incomplete streams `partial` and invalid UTF-8 as `escaped bytes`).
- **Embedded docs**: Run `mooncram docs --list` to browse built-in English reference topics without cloning this repo (e.g., `mooncram docs quickstart`, `recipes`, `troubleshooting`, `invocation`). Names are case-sensitive without `.md`.

### Exit codes and CI

In CI, run `mooncram test tests --color never`:

| Exit code | Meaning |
| --- | --- |
| `0` | Command succeeded (`docs`, `check`, `test` with all cases passing, or `update` / `update --dry-run` without errors) |
| `1` | One or more output or exit-code assertions failed in `test` with no errors |
| `2` | Invalid arguments, parse/build/execution error (takes precedence over assertion failures), or no cases found |

> Always use `mooncram test`—not `update --dry-run`—to gate CI: `update --dry-run` exits `0` when previewing mismatches without errors. Also note that mooncram's exit code is independent of the tested program's expected `[N]` code.

## Documentation index

All guides are available in English and Chinese (the English editions are embedded in the CLI via `mooncram docs <topic>`):

| Topic | Description |
| --- | --- |
| [`quickstart`](internal/docs/mdfiles/quickstart.md) | First test, supported targets, path rules, and `check`/`test`/`update` workflow |
| [`recipes`](internal/docs/mdfiles/recipes.md) | Complete copy-paste templates for stderr, exit codes, patterns, env vars, pipes, and `(no-eol)` |
| [`troubleshooting`](internal/docs/mdfiles/troubleshooting.md) | Step-by-step diagnosis workflow and symptom lookup table |
| [`invocation`](internal/docs/mdfiles/invocation.md) | Full CLI syntax, options, defaults, `check`, and `docs` |
| [`discovery`](internal/docs/mdfiles/discovery.md) | File discovery, exclusions, symlink behavior, and execution order |
| [`markdown`](internal/docs/mdfiles/markdown.md) | Fence syntax, local module declarations, case boundaries, and remote coordinates |
| [`commands`](internal/docs/mdfiles/commands.md) | Shell-free command syntax, path bases, `#cwd`, env vars, and target resolution |
| [`execution`](internal/docs/mdfiles/execution.md) | Toolchain selection, backends, pipelines, output capture, and timeouts |
| [`expectations`](internal/docs/mdfiles/expectations.md) | Line matchers, annotations, glob/regex syntax, and paired `@STDOUT`/`@STDERR` |
| [`reports`](internal/docs/mdfiles/reports.md) | Reading `FAIL` diffs, `ERROR` diagnostics, captured logs, and color rules |
| [`updates`](internal/docs/mdfiles/updates.md) | How `update` renders, normalizes, and preserves expectations |
| [`errors`](internal/docs/mdfiles/errors.md) | Error isolation across documents and atomic file replacement |
| [`summaries`](internal/docs/mdfiles/summaries.md) | Summary counters, `updated 0`, and CLI exit codes |

You can also inspect the runnable [example test document](examples/README.md) or read the [scrut documentation](https://facebookincubator.github.io/scrut/docs/) that inspired mooncram.

## License

[Apache-2.0](LICENSE)
