# Command tokenization and executable selection

Mooncram parses commands directly **without a shell**. Environment variables,
wildcards, and `~` remain literal, and shell redirection is unsupported. After
any temporary environment assignments, every pipeline segment must begin with
`moonx`.

## Path bases at a glance

Keep the four directory concepts distinct:

| Item | Base directory |
| --- | --- |
| Input paths passed to `check`, `test`, or `update` | Startup directory where `mooncram` was launched |
| Local module `moon.mod` | Directly in the startup directory (no parent search) |
| Default working directory for a case (no `#cwd`) | Parent directory of the canonical Markdown file |
| Relative path inside `#cwd(path)` | Parent directory of the canonical Markdown file |
| `.mbtx` script paths and relative file arguments | Current block's working directory |
| Full local package names | Module's source root (`source` in `moon.mod`, or module root by default); builds run against the module root |

> **Canonical** means the real path after resolving symlinks—so a symlinked
> `.md` file uses its target's parent directory. Absolute paths ignore any base.

### Example layout

```text
project/
├── moon.mod                 # name = "user/acme"
├── cmd/tool/                # local executable package
├── docs/
│   └── cases.md
└── fixtures/
    ├── read.mbtx
    └── input.txt
```

Suppose you run `mooncram test docs/cases.md` from `project/`:

- In a block starting with `#cwd(../fixtures)`, `moonx ./read.mbtx input.txt`
  runs `project/fixtures/read.mbtx` with working directory `project/fixtures/`,
  where it can open `input.txt`. Without `#cwd`, it looks in `project/docs/`.
- If the fence header is `mooncram user/acme` and runs
  `moonx user/acme/cmd/tool input.txt`, mooncram builds `project/cmd/tool` from
  `project/moon.mod` while running the binary in `project/fixtures/`.
- Launching mooncram from `project/docs/` causes local module lookup to fail;
  `#cwd` cannot change where `moon.mod` is looked up.

## Command tokenization

Everything after the leading `$` is split into pipeline segments and arguments
directly. Quotes group characters; they do not enable variable expansion.
Reports and updates preserve the original command line verbatim.

| Syntax | Behavior |
| --- | --- |
| Unquoted, unescaped `\|` | Splits pipeline segments (surrounding spaces optional) |
| Unquoted space or tab | Separates arguments (consecutive spaces/tabs collapse) |
| `'text'` | Literal text until the next `'` (backslashes stay literal) |
| `"text"` | Text until the next unescaped `"` |
| `\` outside single quotes | Quotes the very next character literally (works inside `"..."` too) |
| `''` or `""` | Preserves an empty argument |
| Adjacent quoted/unquoted parts | Joined into one argument (`a"b"c` → `abc`) |
| `$NAME` or `${NAME}` | Plain text (same splitting, quoting, and escaping as any word) |

Tokenization details and rejected syntax:

- **No C/JSON escapes**: outside single quotes, `\n` produces `n`, not a
  newline. A trailing backslash or unclosed quote is a parse error.
- **Forbidden control characters**: commands cannot contain CR or LF. Raw NUL
  bytes in Markdown are decoded by cmark as `U+FFFD` (replacement character).
- **Empty pipeline segments**: leading `|`, trailing `|`, or `||` are parse
  errors. Quoted or escaped `|` is a normal character. Pipelines need no spaces
  around `|`:
  ```text
  $ moonx ./producer.mbtx|moonx user/foo/cmd/filter|moonx ./consumer.mbtx
  ```
- **Rejected shell operators**: unquoted, unescaped `&`, `;`, `<`, `>`, `` ` ``,
  `(`, and `)` are rejected anywhere in a word—including redirections like
  `2>&1` and `1>/dev/null`. Quote or escape them to pass them literally
  (`'2>&1'`, `2\>\&1`, `1\>/dev/null`).
- **No shell expansion**: wildcards (`*`), tilde (`~`), and command substitution
  are never expanded. `'$HOME'`, `*`, `~`, and `'$(cmd)'` pass literally;
  unquoted `$(cmd)` is rejected because of its parentheses.

## Working directory (`#cwd`)

Place `#cwd(path)` on the first nonempty logical line of a fence to set the
working directory for that block:

- **Literal extraction**: everything between `#cwd(` and the final `)` is the
  directory path—no trimming, tokenization, escaping, variable expansion, or
  parenthesis matching.
  - `#cwd(../fixtures with spaces)` needs no quotes.
  - `#cwd("foo")` includes the double quotes in the path.
  - `#cwd(a)b(c))` stores `a)b(c)`.
- **Placement rules**: at most one `#cwd(...)` per fence, on its first nonempty
  line (leading blank lines are allowed). Empty paths, missing closing `)`,
  duplicates, or declarations after a command are parse errors.
- **Not a test case**: `#cwd(...)` accepts no expectations or exit codes and is
  not counted as a case. A configuration-only fence is legal (though if an
  entire run has zero cases and zero errors, it reports
  `ERROR no mooncram cases found` and exits `2`).
- **Scope and validation**: `#cwd` applies only to its block and resolves
  relative to the canonical document directory (symlinks and absolute paths are
  resolved to real paths). Mooncram validates every `#cwd` declaration in a
  document—including configuration-only blocks—before running any build or case.
  The directory must already exist (earlier cases cannot create it); missing
  directories cause a single document error blocking all cases and updates in
  that document.
- **Escaping output**: if a program prints a line beginning with `#cwd(`, write
  it with JSON `(escaped)` (the updater escapes it automatically).

## Temporary environment variables

Prefix a pipeline segment with `NAME=value` pairs to override inherited
environment variables for that segment and its build:

```text
$ NAME=value OTHER="${NAME}" moonx ./program.mbtx "${OTHER}"
```

- **Recognition**: only consecutive assignments immediately before `moonx` are
  recognized. The variable name (`[A-Za-z_][A-Za-z0-9_]*`) and `=` must be
  unquoted and unescaped; the value follows normal quoting/escaping rules (empty
  values and additional `=` are allowed).
- **Invalid names & trailing assignments**: words like `9A=x` or `A-B=x` are
  plain words (causing a missing-`moonx` error before `moonx`, or passing as
  arguments after the target). Assignments after `moonx` are ordinary arguments.
- **No variable expansion**: `$NAME`, `${NAME}`, `${}`, `${A-B}`, and
  `${UNCLOSED` are all plain text everywhere (arguments, assignment values,
  paths, `#cwd`, and expected output). In
  `A=new B="${A}" moonx ./program.mbtx "${B}"`, `B` is set to literal `${A}` and
  the argument passed is literal `${B}`.
- **Scoping & case sensitivity**: overrides (including empty strings) apply only
  to that segment and its build; repeated names keep the last value; later
  commands inherit the original environment. Variable names are normalized to
  ASCII uppercase (case-insensitive) on Windows and remain case-sensitive on
  Linux and macOS. Assignments without a command are parse errors.

## Target selection and local modules

After any temporary assignments, each segment must start with `moonx` followed
by a nonempty target (no `moonx` options are accepted before the target).
Commands like `export` fail with `command must start with moonx: export`.

Target classification order:

1. **Local `.mbtx` script** (target ends with `.mbtx`, even if its filename
   contains `@`): resolved relative to the block's working directory (or as an
   absolute path) and must be an existing regular file.
2. **Remote Mooncakes tool** (target contains `@`): must be a valid
   `user/module[/package]@version` coordinate with exact SemVer, even if the
   package name matches the declared local module.
3. **Local executable package** (unversioned target): requires a module
   declaration on the opening fence (e.g., `mooncram user/foo`).

### Local module rules

- **Startup directory `moon.mod`**: before running any case in a document,
  mooncram verifies that every fence module declaration (including
  configuration-only fences) matches `name` in `moon.mod` directly in the
  startup directory (no parent-directory search). Missing/invalid config or name
  mismatches are document errors at the opening fence.
- **Full package names**: for module `user/foo`, use `user/foo` for the root
  package and `user/foo/cmd/boo` for subpackages. Short names (`foo`, `cmd/boo`),
  other modules, and paths (`./foo`) are rejected.
- **Source root**: omitted or empty `source` (`""`) in `moon.mod` means the
  module root; otherwise `source` must be a relative string path staying inside
  the module directory. Non-string `source` values are errors.
- **Executable `moon.pkg`**: the package directory must have a valid `moon.pkg`
  declaring `pkgtype(kind: "executable")`, `pkgtype = {"kind": "executable"}`,
  or `options("is-main": true)`.
- **Module boundaries**: path traversal, empty path components, nested
  `moon.mod` boundaries, and symlinks escaping the module or source root are
  rejected.

Arbitrary binaries, shell commands, and `.mbt` files are not valid targets, and
user targets are never searched on `PATH`. When you need a common CLI utility,
check [mooncakes.io](https://mooncakes.io) before writing a `.mbtx` script: the
`cli` account provides many MoonBit CLI programs (such as `cli/cat`, `cli/jq`,
and `cli/rg`) that can be invoked directly via `moonx` with an exact SemVer
version. Every argument after the target—including `--`, `--version`, and
`--target`—is forwarded unchanged to the program.
