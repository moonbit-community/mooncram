# Build, execution, capture, and timeout

## Execution scope and timeout

`test`, `update`, and `update --dry-run` run programs with your permissions in
the case's working directory, **without** a sandbox or temporary workspace
isolation. Dry-run skips rewriting Markdown, but programs and builds can still
create or modify files.

`--timeout-ms` defaults to `60000` (60 seconds). One deadline per case covers
initial toolchain resolution, target checks, local builds, remote fetching,
execution, and output capture. It is neither reset per subprocess nor shared
across the whole run. Discovery, document parsing, declaration validation,
reporting, and file replacement are outside this per-case deadline.

## Toolchain selection

Mooncram selects **one** MoonBit installation per invocation and reuses it
across all documents, cases, and pipeline segments:

1. Searches the startup `PATH` in order for the first executable `moon`
   (`moon.exe` on Windows), resolving relative/empty `PATH` entries against the
   startup directory (Windows implicit search directories are not used).
2. Follows symlinks (`realpath`) to locate the real installation directory.
3. Requires the resolved `moon` to sit inside a `bin/` directory whose parent
   contains `include/`, `lib/core/`, and an executable `bin/moonc`
   (`moonc.exe` on Windows).

Key rules:

- **No fallback on broken first match**: if the first executable `moon` belongs
  to an incomplete installation, mooncram fails immediately without trying later
  `PATH` entries. Ordinary binaries and symlinks work; version-manager shims are
  unsupported.
- **Companion tools**: builds invoke the resolved `moon`; Wasm execution invokes
  `moonrun` and remote execution invokes `moonx` from that same `bin/`
  directory (preserving the `moonx` entry name). Missing companions cause
  startup errors without falling back to other `PATH` entries.
- **Lazy resolution**: toolchain lookup runs lazily on the first executing case
  (and shares its timeout). `check`, help, and `docs` never resolve or run
  tools.
- **Tool requirements by case**: local builds need `moon`; scripts and Wasm
  packages need `moonrun`; remote packages need `moonx`; native builds need a
  native C toolchain. Local scripts do not require `moonx`, and native-only
  cases do not require `moonrun`. The backend running `mooncram` itself is
  independent of the test target backend.
- **Segment `PATH` overrides**: a segment's `PATH=...` assignment is passed to
  the child process, but never switches the MoonBit installation already
  selected at startup.

## Backends and builds

| Target kind | Backend | Build behavior |
| --- | --- | --- |
| `.mbtx` script | Always Wasm | Built once per segment with `moon run --build-only --target wasm`; returned artifact is executed directly via `moonrun`. |
| Local package | Wasm by default; `--target native` for native | Built from the module root before execution (`moonrun` for Wasm; direct binary for native). |
| Remote package | Always Wasm | Fetched, built, and cached by `moonx` when its pipeline segment starts. |

Build details:

- **Debug vs. release**: local packages and `.mbtx` scripts build in debug mode
  by default. Pass `--release` to `test` or `update` to build all local
  segments in release mode. Remote packages remain handled by `moonx`.
- **Preflight before execution**: mooncram builds every local segment in
  pipeline order before starting any tested program. Underlying tools handle
  build caching; scripts run the artifact produced by preflight directly without
  re-entering the build flow. Later cases build again so script edits made by
  earlier cases take effect.
- **Build failures**: a failed build or invalid artifact JSON is an execution
  error (`phase: build`) and can never satisfy an expected `[N]` exit code.
  Build stdout and stderr appear in error diagnostics; successful build output
  is never mixed into tested program output.

## Pipelines and output capture

- **Concurrent segments & stdin**: pipeline segments run concurrently. Build
  processes and the first segment receive immediate EOF on stdin. Intermediate
  pipes pass raw bytes from one segment's stdout to the next segment's stdin
  without UTF-8 decoding or newline normalization.
- **Captured streams**:
  - **Stdout**: only the **last** segment's stdout is captured for matching.
  - **Stderr**: every segment's stderr is captured concurrently, decoded as
    UTF-8, CRLF-normalized individually, and then concatenated in pipeline order
    (with no added separators) for diagnostics and `@STDERR` assertions.
    Unmarked cases do not match stderr.
  - There is no output-size cap and no live output streaming.
- **Environment and working directory**: builds and tested processes run in the
  validated block directory (canonical document parent by default) and inherit
  mooncram's environment overridden by that segment's temporary assignments.
- **UTF-8 and newline normalization**: all captured streams must be valid UTF-8
  (invalid UTF-8 is an execution error). Every CRLF (`\r\n`) within each
  captured stream is normalized to LF (`\n`) before pipeline stderr
  concatenation, matching, and reporting—so a trailing `\r` from one segment
  followed by a leading `\n` from the next segment does not combine into a
  single LF (the `\r` remains significant). Standalone CR, NUL, ANSI escapes,
  trailing spaces, blank lines, and final-newline state all remain significant.
- **Pipefail exit status**: mooncram waits for all segments and returns the
  rightmost nonzero exit code in pipeline order (regardless of which segment
  finished first), or `0` if all succeed. Ordinary nonzero exit codes are
  assertable via `[N]` and do not stop later cases.

## Timeouts, cancellation, and remote status codes

### Timeouts and cancellation

When a case exceeds `--timeout-ms`, mooncram reports
`timed out after N ms (including build)` as an execution error.

- Directly managed child processes are hard-cancelled and reaped on timeout,
  startup error, capture error, or reserved remote status; all unused pipe
  handles are closed.
- Mooncram cannot guarantee cleanup of detached grandchild processes or rollback
  of filesystem side effects.

### Remote packages and reserved statuses

- **Reserved statuses `255` and `-1`**: for remote commands only, exit statuses
  `255` and `-1` are always treated as execution errors (even if the remote
  program itself exited with them). Exit statuses are watched concurrently so an
  error in any segment cancels the pipeline immediately—a later segment
  succeeding cannot mask an earlier reserved status, and a slow upstream cannot
  delay detecting a downstream one.
- **Fetching lifecycle**: `moonx` manages remote fetching, building, and caching
  after its segment starts. Other pipeline segments may start and produce side
  effects before a remote fetch fails. Remote fetching shares the case's
  `--timeout-ms` budget with local builds and execution.

Any build error, startup/capture error, timeout, or reserved remote status
blocks all document updates and dry-run document diffs for that document.
