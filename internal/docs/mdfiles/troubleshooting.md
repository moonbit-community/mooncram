# Troubleshooting: diagnose and fix failures

Start by targeting a single failing file (replace `tests/example.md` below with
your document) so reports and follow-up commands stay focused. For local
packages, always launch mooncram from the module root containing `moon.mod`.

## Diagnostic workflow

1. **Validate structure without running code**:
   ```sh
   mooncram check tests/example.md
   ```
   Checks Markdown fences, expectations, `#cwd`/module declarations, and local
   targets against the current filesystem. It does not build, fetch remote
   packages, or run programs. (If an earlier case generates a script, `check`
   may report it missing—verify that flow with `test`.)
2. **Run with plain output**:
   ```sh
   mooncram test tests/example.md --color never
   ```
   - `FAIL` (stdout) means the case ran to completion, but output or exit code
     did not match expectations.
   - `ERROR` (stderr) means parsing, configuration, target resolution, build, or
     execution could not complete. Inspect the reported location, `phase`,
     `cwd`, `tool`, and captured logs.
3. **Decide whether to fix code or update expectations**:
   - **Regression / bug**: fix the program and re-run `test`. Do not paper over
     bugs with `update`.
   - **Intentional behavior change**: preview, apply, then verify:
     ```sh
     mooncram update tests/example.md --dry-run
     mooncram update tests/example.md
     mooncram test tests/example.md --color never
     ```
     Review the full diff (including normalization of passing cases and fences)
     before applying, and keep `--target`, `--release`, and `--timeout-ms`
     consistent across all commands.

> Both `test` and `update --dry-run` execute your programs with your permissions
> and without sandbox isolation.

## Mooncram exit codes

These are **mooncram's** exit codes—independent of a tested program's expected
`[N]` status (a program returning `2` can pass a case ending in `[2]`, making
`mooncram test` return `0`).

| Exit code | Meaning | Next step |
| --- | --- | --- |
| `0` | Command completed without errors (`test`: all passed; `check`: structure valid; `update`/dry-run: completed, even if mismatches were reported). | For `update`/dry-run, run `test` to confirm assertions pass. |
| `1` | `test` found assertion mismatches and no errors. | Inspect the diff; fix the program or run `update`. |
| `2` | Invalid arguments, discovery/parse/build/execution error, or no cases found (errors take precedence over mismatches). | Fix the reported `ERROR` before trusting test results. |

## Symptom lookup table

| Symptom | Likely cause / what to check | Recommended action |
| --- | --- | --- |
| `no mooncram cases found` | File suffix must be lowercase `.md`; blocks must use backtick `mooncram` fences with `$ ` commands; outer example fences hide inner blocks; config-only blocks (`#cwd` only) are not cases; directory scans skip hidden entries, `_build`, `target`, and directory symlinks. | Pass the file explicitly (`mooncram check tests/example.md`) and fix the fence or command prefix. |
| Script not found | Relative script paths resolve from `#cwd` or the canonical document's parent—not the startup directory. Check spelling, `.mbtx` suffix, or whether an earlier case creates it. | Fix the path and re-run `check` (or `test` if dynamically generated). |
| `#cwd` directory missing / zero cases run in document | All `#cwd` directories in a document must already exist before any case runs. Relative `#cwd` uses the document directory, and quotes are literal characters in the path. | Create the directory beforehand or fix `#cwd(...)`, then re-run `check`. |
| Module missing or name mismatch | Startup directory must directly contain `moon.mod` (no parent search). Fence name must match `moon.mod` `name` exactly, and targets must use full `module/package` names. `#cwd` does not affect module lookup. | `cd` into the module root, fix the fence/target name, and run `mooncram check <path>`. |
| `no executable package` (`phase: resolve`) | Package `moon.pkg` is missing or does not declare `pkgtype(kind: "executable")`, `pkgtype = {"kind": "executable"}`, or `options("is-main": true)`; or the package crosses a nested `moon.mod` or symlink boundary. | Fix `moon.pkg` or the package path, then re-run `check`. |
| `failed to resolve MoonBit toolchain` | The first executable `moon` on startup `PATH` must resolve to a complete installation (`bin/moonc`, `include`, `lib/core`; `.exe` on Windows). Mooncram does not fall back to later `PATH` entries, and version-manager shims are unsupported. | Repair that installation or place a complete installation's `bin` first on `PATH`, then re-run `test`. (`check` does not probe tools.) |
| `failed to start` `moonrun` or `moonx` | Companions must exist in the selected `moon` installation's `bin` directory (no fallback to other `PATH` entries, and segment `PATH=...` assignments do not switch installations). Check the `tool` path and OS error. | Restore the missing companion or switch startup `PATH` to a complete toolchain. |
| Build failure (`phase: build`) | Compiler/dependency error, missing `main`, or unavailable native C toolchain. Build failures never satisfy `[N]`. | Read the captured build output, fix the build issue, and re-run `test` with the same target. |
| Timeout (`timed out after N ms`) | One deadline covers toolchain lookup, local builds, remote fetches, execution, and output capture. Inspect `phase` and partial logs for hangs, slow builds/downloads, or blocked processes. | Fix hangs; if work legitimately needs more time, pass `--timeout-ms 120000`. |
| Output looks identical but fails | Check exit status, trailing spaces, tabs, blank lines, ANSI escapes, and final newline. Only CRLF→LF is normalized. Diffs render in expectation syntax, not raw bytes. | Run `test --color never` and inspect `(escaped)` / `(no-eol)` on the `+++ actual` side. |
| Unexpected stderr still passes | Unmarked cases check stdout only. | Add paired `@STDOUT` + `@STDERR (empty)` (or `@STDOUT (ignore)` + `@STDERR`) and re-run `test`. |
| `update` prints `FAIL` but says `updated 0` | Any execution error in that document blocks all edits (look for `ERROR` and `Not updating ...`). Concurrent-edit or validation errors can also block writes. | Fix the error, re-run `update --dry-run`, review, apply, and run `test`. |
| `update --dry-run` exits `0` while printing `FAIL` | Exit `0` for `update`/dry-run only means no execution/write errors occurred. | Always run `mooncram test` for pass/fail results and CI checks. |

## Quick tips for invisible characters

- **Empty output**: write no output lines.
- **Single newline (`"\n"`)**: write `"" (escaped)`.
- **No trailing newline**: append ` (no-eol)` to the last line.
- **ANSI escapes from your program**: `--color never` only disables mooncram's
  own styling; it does not strip ANSI sequences emitted by tested programs.
- **Avoid `* (glob)` on whole lines**: keep stable prefixes literal and relax
  only the fields that are genuinely meant to vary.
