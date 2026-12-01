# Complete templates for common assertions

This page provides a self-contained script and Markdown test file demonstrating
all common assertion patterns. Copy both files directly—no `moon.mod`, extra
fixtures, or external dependencies are required.

Make sure `mooncram` and a complete MoonBit toolchain are installed with its
`bin` directory on `PATH`. The script uses `moon`, `moonrun`, and the
standard-library async runtime from that installation.

```text
demo/
└── tests/
    ├── demo.mbtx
    └── recipes.md
```

## 1. The script (`tests/demo.mbtx`)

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

## 2. The test document (`tests/recipes.md`)

*(Omit the outer four-backtick `markdown` wrapper when creating the file.)*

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

## 3. Run the templates

From `demo/`, run:

```sh
mooncram check tests/recipes.md
mooncram test tests/recipes.md
```

- `check` prints `8 cases, 0 errors` and exits `0`.
- `test` prints `8 cases, 0 failed, 0 errors` and exits `0` (including the case
  whose program intentionally exits with `2`).

## 4. How to adapt each template

- **Paired `@STDOUT` and `@STDERR`**: Both markers are required whenever you
  assert stderr. `(ignore)` skips checking content for that stream; `(empty)`
  requires zero bytes (even a single newline fails). Exit status is still
  checked in every form and defaults to `0`.
- **Exact vs. glob vs. regex**: Prefer exact lines for fixed output. Use
  `(glob)` for free-form dynamic text or `(regex)` when the dynamic value must
  match a specific format. Keep stable prefixes (like `version: `) literal and
  avoid whole-line `* (glob)` wildcards. Each pattern matches one complete line
  and never skips extra lines.
- **Temporary environment variables**: Prefix assignments (`DEMO_NAME=...`)
  affect only that pipeline segment and its build, never later cases. The
  program reads the variable from its environment; `$DEMO_NAME` in command
  arguments stays literal.
- **Pipelines**: Every segment must start with `moonx`. Stdout assertions match
  the last segment's stdout; stderr from all segments is concatenated in order.
  Exit code uses pipefail (rightmost nonzero status, or `0`). Shell `cat` is not
  available, so this self-contained template uses the script's own `copy`
  subcommand. In real tests, check [mooncakes.io](https://mooncakes.io) first—
  the `cli` account hosts many ready-to-use MoonBit CLIs (such as `cli/cat`,
  `cli/jq`, and `cli/rg`) that run directly via `moonx` with an exact SemVer
  version—and write a custom `.mbtx` helper only if nothing suitable exists.
- **Prompts and trailing whitespace**: JSON escaping (`(escaped)`) makes
  trailing spaces and control characters explicit, and `(no-eol)` asserts that
  the final line has no terminating newline.
