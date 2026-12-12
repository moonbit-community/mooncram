# Markdown recognition and case boundaries

Documents are read as UTF-8; decoding failures are reported as document errors.

## Which code blocks are recognized

Mooncram runs fenced code blocks that meet all of these rules:

- **Backtick fences only**: opening fences must use at least three backticks
  (longer valid backtick fences also work). Tilde fences (`~~~`) and indented
  code blocks are silently ignored.
- **Exact language tag**: the info string's language tag (its first
  whitespace-delimited word) must be exact lowercase `mooncram`
  (case-sensitive; e.g., `mooncram_extra` is ignored). Other languages and
  fences nested inside larger example blocks are silently ignored.
- **Optional module declaration**: you may follow `mooncram` with whitespace and
  one module name, such as `mooncram user/foo`. This declaration applies only to
  that fence. Multiple words or invalid module names are parse errors on the
  opening line.
- **Valid module/package names**: nonempty `/`-separated components containing
  only ASCII letters, digits, `_`, `-`, or `.` (`.` and `..` components are
  forbidden).
- **Closed and non-empty**: every recognized fence must have a closing fence and
  at least one `$ ` command or `#cwd(...)` declaration. Unclosed or empty
  `mooncram` blocks are document parse errors.
- **Containers supported**: `mooncram` fences inside lists and block quotes work
  normally; Markdown container prefixes and fence indentation are stripped
  before parsing lines.

## A complete local example

Ensure `mooncram` and a complete MoonBit toolchain are installed with the
toolchain's `bin` directory on `PATH`. Create the following files in a new
`demo/` directory (no repository checkout or external dependencies required):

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

**`moon.mod`**:

```text
name = "user/foo"
```

**`cmd/main/moon.pkg`**:

```text
import { "moonbitlang/core/env" }

pkgtype(kind: "executable")
```

**`cmd/main/main.mbt`**:

```mbt
fn main {
  if @env.args().get(1) is Some("--version") {
    println("my-cli 1.0.0")
  } else {
    println("my-cli")
  }
}
```

**`tests/hello.mbtx`**:

```mbt
---
import { "moonbitlang/core/env" }
---

fn main {
  let name = @env.args().get(1).unwrap_or("World")
  println("Hello, \{name}!")
}
```

**`tests/cases.md`** *(omit the outer four-backtick `markdown` wrapper)*:

````markdown
```mooncram user/foo
$ moonx ./hello.mbtx "Moon Bit"
Hello, Moon Bit!

$ moonx user/foo/cmd/main --version
my-cli 1.0.0
```
````

From `demo/`, run:

```sh
mooncram check tests/cases.md
mooncram test tests/cases.md
```

`check` prints `2 cases, 0 errors` and `test` prints `2 cases, 0 failed, 0 errors`
(both exit `0`). `./hello.mbtx` resolves relative to `demo/tests/`, while
`user/foo` resolves against `demo/moon.mod` because mooncram starts in `demo/`.

## Case boundaries

Inside a parsed `mooncram` code block:

- **Working directory declaration**: a line starting with `#cwd(` begins a
  directory declaration (and closes any preceding expectation span). It must be
  the first nonempty logical line in the block.
- **Command start**: a line starting with `$ ` starts a new command and test
  case. A bare `$` line is also recognized as a command start and rejected as an
  empty command. (`$` followed by a tab is not a command prefix.)
- **Before the first command**: only empty lines and at most one valid
  `#cwd(...)` line are allowed; any other text is a parse error.
- **Expectation lines**: every line after a command up to the next command,
  `#cwd(...)` line, or closing fence belongs to that case's expectation, except
  trailing completely empty lines.
- **Separator blanks vs. output blanks**: completely empty lines at the end of a
  case span are stripped as visual separators. Empty lines *inside* the
  remaining span are real empty output lines; lines containing spaces or tabs
  are never treated as empty separators.
- **Single-line commands only**: commands cannot span multiple lines, and there
  is no comment or setup/teardown syntax inside a `mooncram` block.

> If a program prints a line starting with `$ ` or `#cwd(`, write it as a JSON
> string with `(escaped)` so it is not parsed as syntax.

The entire Markdown document is parsed before any case in it runs. A single
parse error prevents every case in that document from executing (including cases
before the error), while later documents continue normally. Line numbers in
diagnostics are one-based positions in the original Markdown file.

## Remote package coordinates

Run published Mooncakes executables directly using
`$ moonx user/module[/package]@version <args...>`:

````markdown
```mooncram
$ moonx moonbit-community/mooncram@0.0.3 --version
0.0.3
```
````

Coordinate rules:

- **Path**: at least two nonempty `/`-separated components following the same
  character rules as module/package names.
- **Exact SemVer version**: `MAJOR.MINOR.PATCH`, optionally followed by
  `-prerelease` and/or `+build`.
  - Core version numbers and purely numeric prerelease identifiers cannot have
    leading zeros; build identifiers may.
  - Identifiers contain ASCII letters, digits, and hyphens, separated by `.`
    with no empty segments.
  - `latest`, version ranges, wildcards, and malformed versions are rejected
    during target resolution.
- **Independence from local modules**: remote coordinates do not require a
  fence module declaration. Targets ending in `.mbtx` are always resolved first
  as standalone scripts (even if their filename contains `@`), and other
  unversioned targets are treated as local packages. `check` validates
  coordinate syntax without contacting the registry.
