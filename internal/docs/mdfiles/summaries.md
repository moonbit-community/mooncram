# Counters, summaries, and process exit status

## Mooncram process exit codes

These exit codes belong to **mooncram** itself and are independent of any tested
program's expected `[N]` status (a program returning `2` can pass a case ending
in `[2]`, making `mooncram test` return `0`).

| Exit code | When it happens |
| --- | --- |
| `0` | Help, `--version`, or `docs` succeeded; `check` validated ≥1 case with 0 errors; `test` ran ≥1 case with 0 errors and 0 mismatches; or `update` / `update --dry-run` finished with 0 errors (even if mismatches occurred). |
| `1` | `test` recorded ≥1 assertion mismatch and 0 errors. |
| `2` | Invalid arguments, discovery failure, any recorded document/case error, or zero cases found. |

> **Always use `test` in CI.** `update --dry-run` can print `FAIL`, propose
> diffs, and still exit `0`. Errors always take precedence over mismatches.

## Summary formats

After processing all discovered files, mooncram prints one summary line to
**stdout**:

| Subcommand | Format | Example |
| --- | --- | --- |
| `check` | `<total> cases, <errors> errors` | `3 cases, 0 errors` |
| `test` | `<total> cases, <failed> failed, <errors> errors` | `3 cases, 1 failed, 0 errors` |
| `update` | `<total> cases, updated <updated>, <errors> errors` | `3 cases, updated 1, 0 errors` |
| `update --dry-run` | `<total> cases, would update <updated>, <errors> errors` | `3 cases, would update 1, 0 errors` |

## Counter definitions

| Counter | Meaning |
| --- | --- |
| `total` | Cases attempted (incremented before each case is checked or run). Includes cases with target-resolution or execution errors; excludes `#cwd` directives and cases inside documents that failed parsing or declaration validation. |
| `failed` | Completed cases whose output and/or exit code did not match expectations. Execution errors are counted separately under `errors`. Shown only for `test`. |
| `errors` | Sum of per-case target-resolution/execution errors plus document read, parse, declaration-validation, and update errors. A parse or declaration failure counts as `1` document error. |
| `updated` | Distinct cases changed in successfully written documents (or eligible dry-run diffs), including pure normalization and every case sharing modified fence backticks. Counted once per case, never per line. |

## Edge cases

- **Why `update` can print `FAIL` yet report `updated 0`**: suppressed documents
  (due to a later execution error) and failed writes never contribute to
  `updated`.
- **Zero cases with document errors**: if a document fails to parse and zero
  cases were attempted, mooncram still prints a summary (such as
  `0 cases, 1 errors` for `check`, or `0 cases, 0 failed, 1 errors` for `test`)
  and exits `2`.
- **When no summary is printed**: argument/discovery failures, help/version,
  `docs`, and the special empty-run path (`total == 0 && errors == 0`, which
  prints `ERROR no mooncram cases found` and exits `2`).
