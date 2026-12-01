# Invocation and command-line parsing

## Synopsis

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

When running directly from a repository checkout:

```sh
moon run . -- check examples/README.md
moon run . -- test examples/README.md
moon run . -- update examples --dry-run
```

The first `--` separates `moon` options from `mooncram` arguments; a second
`--` after the subcommand ends `mooncram`'s own option parsing.

## Subcommands

| Subcommand | Behavior |
| --- | --- |
| `check` | Validate Markdown syntax, declarations, expectations, and local target resolution without building or running programs. |
| `test` | Build and run cases, comparing captured output and exit status against expectations. |
| `update` | Run cases and rewrite/normalize expectations in place, including passing cases. |
| `update --dry-run` | Run cases and print proposed document diffs without writing Markdown files. |
| `docs --list` | List embedded documentation topic names and summaries. |
| `docs <document-name>` | Print one embedded English Markdown document to stdout. |
| `help`, `-h`, `--help` | Print help to stdout and exit `0` without discovering files or running cases. |
| `-V`, `--version` | Top-level only: print the version string followed by a newline and exit `0`. |

Important notes:

- A subcommand is required unless requesting top-level help or version (an empty
  invocation is an argument error, not an implicit `test`).
- `-V` / `--version` are top-level only (`mooncram test --version` is an error).
- `test`, `update`, and `update --dry-run` execute programs with your
  permissions and no sandbox. Dry-run only skips modifying Markdown files—it
  does not prevent program side effects.
- Use `test` for CI: `update --dry-run` can print mismatches and still exit `0`.

## Options and defaults

| Option | Allowed on | Default | Accepted values and effect |
| --- | --- | --- | --- |
| `--target VALUE` | `test`, `update` | `wasm` | `wasm` or `native`. Selects the backend for local packages; scripts and remote packages always use Wasm. |
| `--release` | `test`, `update` | Off (debug) | Build local packages and `.mbtx` scripts in release mode. Takes no value. Remote builds remain managed by `moonx`. |
| `--timeout-ms N` | `test`, `update` | `60000` | Positive signed 32-bit integer (`1..2147483647`, ASCII digits only; leading zeros allowed, no signs/spaces/decimals). Shared per case across toolchain lookup, builds, remote fetch, execution, and capture. |
| `--color VALUE` | `check`, `test`, `update` | `auto` | `auto`, `always`, or `never`. Controls mooncram report coloring. |
| `--dry-run` | `update` only | Off | Print proposed document diffs without overwriting files. Takes no value. |

### Option placement and rules

- Options and flags must follow their subcommand and may appear before, between,
  or after `paths`.
- Value options accept both `--name value` and `--name=value`, have no short
  aliases, and **cannot be repeated** (repeating a value option is an error).
- Boolean flags (`--dry-run`, `--release`) may be repeated and stay enabled.
- Placing case options before a subcommand or on an unsupported subcommand
  (such as `--target` on `check` or `docs`, or `--dry-run` on `test`) exits `2`.
- Unknown options, missing values, and invalid values exit `2`.

### Paths and `--`

`check`, `test`, and `update` accept zero or more `paths` (defaulting to `.`).
Use `--` after a subcommand to treat all remaining arguments as paths—including
filenames starting with `-`:

```sh
mooncram test --target native docs README.md --color never
mooncram test docs --target native --release
mooncram update docs --target native --release --dry-run
mooncram test -- -example.md
```

Mooncram does not expand path globs itself (your shell expands them before
launching mooncram). Markdown fences only declare local module names; target
backend, build mode, and timeout are always controlled via CLI options.

## Embedded documentation (`docs`)

Read built-in English reference guides without cloning the repository:

```sh
mooncram docs --list
mooncram docs quickstart
mooncram docs recipes
mooncram docs troubleshooting
mooncram docs invocation
```

- `--list` prints all topic names and one-line summaries.
- `mooncram docs <name>` prints that topic's Markdown directly to stdout
  (uncolored, with no summary line).
- Topic names are case-sensitive and omit `.md` and directory paths.
- Pass either `--list` or one topic name, never both. With no arguments (or
  `-h`/`--help`), `docs` prints help.
- `docs` accepts no case options (`--target`, `--release`, `--timeout-ms`,
  `--color`), does not touch files or run tools, and exits `0` on success or
  `2` on unknown names / invalid arguments.

## Validation without execution (`check`)

`check` runs the same discovery, Markdown parsing, command/expectation
validation, and document-level module/`#cwd` validation as `test` and `update`
(including configuration-only fences), then resolves every pipeline segment
against the current filesystem:

- Verifies `.mbtx` script files exist.
- Verifies local executable package names, `moon.pkg` configuration, and module
  boundaries.
- Validates exact SemVer syntax on remote coordinates.

What `check` does **not** do:

- It does not resolve the MoonBit toolchain, build code, download dependencies,
  verify remote registry existence, spawn subprocesses, apply a case timeout,
  or modify files.
- If a later case depends on a script generated by an earlier case, `check` may
  report it missing (`test` and `update` resolve targets at runtime and support
  this pattern).

Error handling and summary:

- A parse or declaration-validation error counts as `1` document error and skips
  checking cases in that document.
- A target-resolution error counts as `1` case error, skips remaining segments
  of that case, and continues with later cases and files.
- Summary format: `N cases, E errors`. If zero cases and zero errors occur,
  `check` writes `ERROR no mooncram cases found` to stderr, prints no summary,
  and exits `2`.
