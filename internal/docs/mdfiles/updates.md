# Update rendering and preservation

`update` uses the exact same parsing, execution, comparison, and `FAIL`
reporting flow as `test`, then regenerates expectations from observed results.

## Key precautions before updating

- **`--dry-run` still runs code**: both `update` and `update --dry-run` build
  and execute your programs with your permissions and without sandbox isolation.
  Dry-run only prevents modifying Markdown files—programs can still change files
  on disk.
- **Passing cases are normalized too**: every successfully executed case is
  rendered. Redundant escaping or overly long/short fences may be normalized
  even for cases that already passed—always inspect the full document diff.
- **Execution errors block the whole document**: any build, target-resolution,
  timeout, or execution error cancels all edits and dry-run diffs for that
  document. Other documents can still update; earlier writes and program side
  effects are not rolled back.
- **Exit `0` does not mean tests passed**: `update --dry-run` can print `FAIL`
  and exit `0` when the preview itself completed without errors. Always verify
  with `test` (and use `test` in CI).

## Recommended workflow

When behavior changes intentionally, preview, review, apply, and verify:

```sh
mooncram update tests/example.md --dry-run
mooncram update tests/example.md
mooncram test tests/example.md
```

Keep `--target`, `--release`, and `--timeout-ms` identical across all three
steps—for example, with native release builds:

```sh
mooncram update tests/example.md --target native --release --dry-run
mooncram update tests/example.md --target native --release
mooncram test tests/example.md --target native --release
```

Fix unintended regressions in your program before updating expectations.

## What `update` changes and what it preserves

### Idempotency and change detection

A document is written (or shown as a dry-run diff) only when its bytes actually
change. Running `update` again with unchanged program output leaves the file
untouched and reports `updated 0`.

### Expectation lines and patterns

- **Preserved patterns**: `(glob)` and `(regex)` lines that still match the
  corresponding actual output line are kept verbatim.
- **Changed / added / removed lines**: new or changed output without a matching
  pattern becomes an exact expectation; expectations for removed output are
  deleted.
- **Normalization**: exact lines may be normalized (for example, stripping
  unnecessary `(escaped)` wrappers), even on passing cases. `(no-eol)` is
  updated to match whether the actual stream ended with a newline.
- **Automatic escaping**: ordinary text is written directly; JSON `(escaped)`
  automatically protects control characters and lines that could be parsed as a
  command (`$ `), `#cwd(`, stream marker, annotation suffix, or final `[N]`
  exit-status marker. Empty output emits no lines; significant blank lines use
  `"" (escaped)` where needed.
- **Exit codes**: exit code `0` is omitted (even if previously written as `[0]`);
  nonzero exit codes use canonical `[N]`.

### Paired streams (`@STDOUT` / `@STDERR`)

- Preserves marker order, leading/separator blank lines, `(ignore)` sections,
  and satisfied `(empty)` constraints.
- If a stream with `(empty)` produces output, it becomes a plain `@STDOUT` or
  `@STDERR` section with rendered lines.
- Each stream is updated independently.

### Fence length and surrounding Markdown

- **Shared fence backticks**: all cases in a fence share the shortest safe
  backtick length of at least `3`—fences grow if output looks like a closing
  fence, and shrink if unnecessarily long (including for passing cases).
- **Minimal surgical edits**: only expectation spans and fence backticks change.
  Commands, `#cwd` / module declarations, surrounding prose, separator blanks,
  and document-ending newline state stay intact. Existing rows keep their
  Markdown container prefixes and line endings where possible; newly inserted
  rows inherit the command's layout, with indentation adjusted if needed so
  leading spaces survive Markdown parsing.

## Pre-write validation and dry-run output

Before writing or printing a document diff, mooncram re-parses the generated
Markdown and verifies that:

1. All cases, commands, pipelines, fences, and `#cwd`/module declarations match
   the original document.
2. Every updated expectation matches its captured output and exit status.

Any validation failure cancels the entire document update. Each changed case
counts once in `updated` (including pure normalization); changing a fence's
backtick length counts every case inside that fence.

In `--dry-run` mode, each document with changes prints the following diff (in
addition to any individual `FAIL` reports):

```text
--- <canonical-file>
+++ <canonical-file> (updated)
<document diff hunks>
```
