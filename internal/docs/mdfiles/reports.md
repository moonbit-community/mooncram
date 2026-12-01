# Reports, diagnostics, and color

## Assertion failure reports (`FAIL`)

Passing cases print nothing individually. When output or exit status does not
match, `test`, `update`, and `update --dry-run` all write a `FAIL` report to
**stdout**:

```text
FAIL <canonical-file>:<command-line>
  $ <original command text>
  exit: expected <expected-status>, actual <actual-status>
--- expected
+++ actual
<diff hunks>
```

How to read `FAIL` reports:

- **Expectation syntax on the actual side**: diffs include three lines of
  context, and `+++ actual` renders observed output in **expectation syntax**
  (with `(escaped)`, `(no-eol)`, nonzero `[N]` markers, and preserved matching
  patterns)—not a raw byte dump.
- **Unmarked cases**: show a single `--- expected` / `+++ actual` diff for
  stdout and exit code. If stderr is non-empty, `--- diagnostic stderr` is
  appended with normalized text (ensuring a trailing newline). Passing cases
  never print diagnostic stderr.
- **Paired (`@STDOUT` / `@STDERR`) cases**: only failing content constraints
  produce diffs, labeled `--- expected @STDOUT` / `+++ actual @STDOUT` or
  `--- expected @STDERR` / `+++ actual @STDERR`. Ignored streams produce no
  content diff. Exit status appears once in the header. If stderr already has a
  content diff, it is not repeated as `--- diagnostic stderr`; ignored stderr is
  still printed for diagnosis when another assertion fails.

## Error diagnostics (`ERROR`)

Parse, configuration, target-resolution, build, timeout, and I/O errors go to
**stderr** using the most precise available location and context:

```text
ERROR <file>[:<line>[:<column>]]: <summary>
  <line> | <source before>⟦<highlighted range>⟧<source after>
  note: <related file>:<line>[:<column>]: <message>
  <line> | <related source excerpt>
  $ <original command text>
  phase: <resolve|build|start|run|capture>
  segment: <index>/<count> (<executable>)
  tool: <actual tool or artifact>
  cwd: <working directory>
  cause: <underlying reason>
  hint: <actionable suggestion>
--- captured <build|run> <stdout|stderr> (segment <index>/<count> (<executable>))
<captured output>
```

### Source excerpts and positions

- **One-based coordinates**: line and column numbers are 1-based positions in
  the original Markdown file (including list and block-quote prefixes). Columns
  count UTF-16 code units (a tab is `1`; `😀` is `2`). When an exact span is
  unavailable, the full known line may be highlighted without a column number.
- **Highlighting (`⟦…⟧`)**: brackets mark the affected text; an empty `⟦⟧`
  marks a zero-width position. Related locations appear under `note:` with
  their own source excerpts when available. Tabs, control characters, and
  literal `⟦`/`⟧` are escaped in excerpts, while column numbers still refer to
  the original unescaped line.
- **Omitted fields**: only available fields are printed. CLI argument errors
  omit file prefixes; document parse errors without a command omit the command
  line; and the separate `$ ...` command line is omitted if a primary or related
  excerpt already shows it.
- **Causes & hints**: OS errors, dependency errors, and configuration-parser
  diagnostics appear under `cause`. Option validation errors name the option,
  actual value, and valid range/values; argument syntax errors keep contextual
  help.

### Captured logs in execution errors

Build failures, startup failures, reserved remote statuses, read errors, and
timeouts attach captured output:

- **Ordering**: final stdout first, followed by each segment's unmerged stderr
  in pipeline order. Empty logs are omitted; captured logs are never truncated;
  successful build artifact JSON is not repeated.
- **Partial & binary markers**:
  - `; partial` means the stream had not reached EOF when cancelled (only bytes
    read so far are shown).
  - `; escaped bytes` appears on invalid UTF-8 errors, displaying the full byte
    sequence with byte escapes.
- **Post-error drain**: log readers stay alive while directly managed children
  are cancelled and reaped, plus up to `100` ms after cleanup (still bounded by
  the original `--timeout-ms`). Readers never block indefinitely on detached
  descendants. The first recorded error stays primary and is never overwritten
  by secondary cleanup errors.
- **Timeouts**: include `timed out after N ms (including build)` along with the
  last `phase`, build target, or unfinished pipeline segments. Remote downloads
  and execution inside `moonx` belong to `run`; waiting for stream EOF after
  processes exit belongs to `capture`.

## Color rules (`--color`)

Color mode is decided once after file discovery:

| Value | Behavior |
| --- | --- |
| `always` | Enables mooncram's ANSI colors even if `NO_COLOR` or `TERM=dumb` is set. |
| `never` | Disables mooncram's ANSI colors. |
| `auto` *(default)* | Disables colors when `NO_COLOR` is set (even empty) or `TERM=dumb`; otherwise enables colors only if `/dev/stdout` is a character device (probe errors disable color). |

`FAIL` headers and removed diff lines (`-`) are red; added diff lines (`+`) are
green. Summaries and `ERROR` lines are uncolored. `--color` affects only
mooncram's own output—it never strips ANSI escapes emitted by tested programs
or alters their color settings.
