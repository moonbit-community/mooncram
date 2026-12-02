# Quickstart: your first CLI test

Mooncram tests MoonBit CLI programs using commands and expected outputs written
in Markdown.

## Supported targets

| Target | Command inside a `mooncram` block | Prerequisites | Backend |
| --- | --- | --- | --- |
| Standalone script | `moonx ./hello.mbtx` | Existing `.mbtx` file (relative to the block's working directory or absolute). No module declaration needed. | Always Wasm |
| Local executable package | `moonx user/acme/cmd/tool` | Fence header `mooncram user/acme`; launch from the directory whose `moon.mod` declares that exact `name`. Package `moon.pkg` must declare `pkgtype(kind: "executable")`, `pkgtype = {"kind": "executable"}`, or `options("is-main": true)`. | Wasm by default; `--target native` for native |
| Remote executable package | `moonx user/tool[/package]@1.2.3` | Published Mooncakes executable with an exact SemVer version; fetched and cached by `moonx`. No module declaration needed. | Always Wasm |

Important command rules:

- Arbitrary binaries, `.mbt` files, and shell commands (`echo`, `cat`, etc.) are
  not supported targets.
- Every pipeline segment must start with `moonx` (after any temporary
  environment variable assignments).
- Commands run **without a shell**: environment variables, wildcards, and `~`
  are not expanded, and redirections are unsupported.

> **Tip — check Mooncakes before writing a `.mbtx` helper**: Because shell
> utilities are not available, look on [mooncakes.io](https://mooncakes.io)
> first when you need common CLI tools (for fixtures, pipelines, or filtering).
> The `cli` account on Mooncakes publishes many MoonBit CLI programs—such as
> `cli/cat`, `cli/jq`, and `cli/rg`—that can be invoked directly with `moonx`
> (using an exact SemVer version). Write a custom `.mbtx` script only when no
> existing CLI on Mooncakes fits your need.

## Key rules before you run

- **Assertions**: By default, cases check **stdout** and expect exit code `0`.
  To assert **stderr**, include both `@STDOUT` and `@STDERR` markers.
- **Path bases**: Local modules read `moon.mod` directly in the startup
  directory (no parent search). Scripts and relative file arguments use the
  block's working directory (the canonical document's parent by default, or
  `#cwd`). `#cwd` never changes module lookup.
- **No sandbox**: `test`, `update`, and `update --dry-run` run programs with
  your permissions in the real filesystem. Dry-run skips modifying Markdown, but
  programs can still create or change files. Use `check` to validate without
  running code.
- **Per-case timeout**: The default `60000` ms deadline covers toolchain lookup,
  builds, remote fetching, execution, and output capture for each case.

## Step 1: Create a script and test document

Make sure `mooncram` and a complete MoonBit toolchain are installed with the
toolchain's `bin` directory on `PATH`. This example needs no repository
checkout, `moon.mod`, or external dependencies.

Create two files under any directory:

```text
demo/
└── tests/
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

**`tests/hello.md`** *(omit the outer four-backtick `markdown` wrapper when creating the file)*:

````markdown
# Greeting

The script greets the user.

```mooncram
$ moonx ./hello.mbtx
Hello, MoonBit!
```
````

How mooncram reads this file:

- Only backtick fences labeled `mooncram` are executed.
- A `$ ` line starts a new test case; lines below it assert stdout.
- The expected program exit code defaults to `0`.
- Stderr is ignored for matching unless both `@STDOUT` and `@STDERR` are used.

## Step 2: Check and run

From `demo/`, run:

```sh
mooncram check tests/hello.md
mooncram test tests/hello.md
```

Expected output (both exit with `0`):

- `check`:

  ```text
  1 cases, 0 errors
  ```

- `test`:

  ```text
  1 cases, 0 failed, 0 errors
  ```

Notes on what just happened:

- Passing cases produce no individual output—only the summary line.
- `tests/hello.md` is resolved from your startup directory (`demo`), while
  `./hello.mbtx` is resolved from the document directory (`demo/tests`).
- `check` validates syntax and existing targets without compiling or running
  code. (A script created dynamically by an earlier case may be reported missing
  by `check`; `test` resolves targets as cases execute.)
- Mooncram's exit code is independent of the tested program's exit code: a
  program exiting with `2` passes a case ending in `[2]`, and `mooncram test`
  exits `0` when all cases pass (`1` on assertion mismatches without errors, `2`
  on errors or no cases found).

## Step 3: Handle changed output

When a program's output changes:

- **Unintended change**: fix the program and re-run `mooncram test`.
- **Intentional change**: preview the update, review the full diff, apply it,
  and re-verify with `test`:

```sh
mooncram update tests/hello.md --dry-run
mooncram update tests/hello.md
mooncram test tests/hello.md
```

Keep three things in mind when updating:

1. **Passing cases are normalized too**: `update` processes every case in the
   document and may normalize redundant escaping or fence lengths. Always review
   the full diff.
2. **Errors block the whole document**: an execution error in any case suppresses
   all expectation updates and dry-run diffs for that document (other documents
   can still update).
3. **Verify with `test`**: `update --dry-run` can print `FAIL` and still exit
   `0` (meaning the preview itself completed without errors). Always use `test`
   for CI pass/fail decisions, and keep `--target`, `--release`, and
   `--timeout-ms` identical across `update --dry-run`, `update`, and `test`.
