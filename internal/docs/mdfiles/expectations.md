# Expectations, line matching, and exit status

By default, a test case asserts **stdout** and program exit code **`0`**. It
does not assert stderr unless you explicitly include both `@STDOUT` and
`@STDERR` markers once each:

- Use `@STDOUT (ignore)` + `@STDERR` to assert stderr only.
- Use `@STDOUT` + `@STDERR (empty)` to require stderr silence alongside stdout.

A trailing `[N]` line sets the tested program's expected exit code—independent
of mooncram's own exit code. A program exiting with `2` passes a case ending in
`[2]`, making `mooncram test` exit `0` when all cases pass. Build failures and
timeouts are execution errors and never satisfy `[N]`.

## Shared example script

The examples in this guide share one script. Install `mooncram` and a complete
MoonBit toolchain with its `bin` directory on `PATH`. No `moon.mod`, repository
checkout, or external downloads are needed—the script imports only
`moonbitlang/core` standard-library packages.

```text
demo/
└── tests/
    ├── output.mbtx
    ├── escaped.md
    └── streams.md
```

**`tests/output.mbtx`**:

```mbt
---
import {
  "moonbitlang/core/async",
  "moonbitlang/core/async/stdio",
  "moonbitlang/core/env",
}
---

async fn main {
  match @env.args().get(1).unwrap_or("result") {
    "result" => @stdio.stdout.text.write("result\n")
    "special" => {
      @stdio.stdout.text.write("$ this is output\n[2]\n```\n")
      @stdio.stdout.text.write("\u001b[31mred\u001b[0m\n\nfinal text")
      @env.exit(3)
    }
    "--invalid" => {
      @stdio.stderr.text.write("error: invalid argument\n")
      @env.exit(2)
    }
    _ => @env.exit(3)
  }
}
```

## Choosing a matching strategy

Start with fixed inputs and exact output, relaxing only fields that genuinely
vary:

| Strategy | When to use | Example |
| --- | --- | --- |
| Exact *(default)* | Output text, numbers, and spaces should stay fixed. | `processed 3 files` |
| `(glob)` | A field can contain arbitrary text while surrounding wording stays fixed. | `saved report-*.json (glob)` |
| `(regex)` | A dynamic field must conform to a specific pattern or value set. | `processed [0-9]+ files (regex)` |
| `(escaped)` | Fixed output has control chars, trailing spaces, or looks like test syntax. | `"ready> " (escaped) (no-eol)` |

Best practices:

- Prefer deterministic fixtures over wildcards when you control the input.
- Avoid whole-line `* (glob)` or `.* (regex)` for meaningful output—they hide
  changed labels, empty fields, and errors. Keep stable prefixes and units
  literal.
- Every expectation line matches **exactly one** output line; patterns never
  skip extra lines or ignore missing final newlines.

## Passing criteria and exit codes

An unmarked case passes only when all four conditions hold:

1. Pipeline exit status equals the expected code (default `0`).
2. Final stdout has the exact same number of lines.
3. Each output line matches its corresponding expectation line.
4. Whether the final line ends with LF matches `(no-eol)`.

### Exit-code marker `[N]`

After trailing blank separator lines are stripped, if the last line is shaped
exactly as `[N]` (optional `-` followed by ASCII digits; leading zeros allowed;
no `+` or spaces), it sets the expected signed 32-bit exit status:

- Out-of-range integers are parse errors.
- A status-shaped line appearing *earlier* in the output is treated as ordinary
  output.
- Negative statuses correspond to signal termination as reported by the process
  runtime.
- Every nonzero status is assertable except remote `255` and `-1`.

### Empty output vs. blank lines vs. `(no-eol)`

| Actual output (JSON notation) | Expectation lines |
| --- | --- |
| `""` | *(no output lines)* |
| `"\n"` | `"" (escaped)` |
| `"hello\n"` | `hello` |
| `"hello"` | `hello (no-eol)` |
| `"hello\n\n"` | `hello` followed by `"" (escaped)` |

## Line annotation suffixes

Annotations are case-sensitive suffixes including their leading ASCII space
(trailing spaces prevent suffix recognition):

| Suffix | Behavior |
| --- | --- |
| *(none)* | Exact line equality, including spaces and tabs |
| ` (escaped)` | Parse the preceding text as a JSON string, then match exactly |
| ` (glob)` | Whole-line glob match (see syntax below) |
| ` (regex)` | Whole-line regex match (see syntax below) |
| ` (no-eol)` | Require no trailing LF on the last line of that stream; follows any matcher suffix |

Annotation rules:

- At most one matcher suffix is parsed after stripping an optional trailing
  ` (no-eol)`—for example, `"literal (glob)" (escaped)` matches the literal
  text `literal (glob)`.
- Unknown parenthesized suffixes (such as `(equal)` or `(foo)`) are ordinary
  literal text: `hello (foo) (no-eol)` matches `hello (foo)` with no trailing
  LF.
- Use `(escaped)` to match a recognized suffix literally or include control
  characters. Decoded `(escaped)` strings cannot contain LF (split into separate
  lines instead).
- `(no-eol)` is valid only on the last output line of a stream and cannot be
  combined with an exact empty line (omit output lines for empty output).
- There are no optional-line, repetition, or line-skipping annotations.

### Escaping example (`tests/escaped.md`)

*(Omit the outer four-backtick `markdown` wrapper when creating the file.)*

````markdown
```mooncram
$ moonx ./output.mbtx special
"$ this is output" (escaped)
"[2]" (escaped)
"```" (escaped)
"\u001b[31mred\u001b[0m" (escaped)
"" (escaped)
final text (no-eol)
[3]
```
````

From `demo/`, `mooncram check tests/escaped.md` prints `1 cases, 0 errors` and
`mooncram test tests/escaped.md` prints `1 cases, 0 failed, 0 errors` (both
exit `0`).

## Glob and regex syntax

### Glob rules

- Operates on **Unicode characters**, not bytes, with no special handling for
  `/` or filesystem expansion.
- `*` matches zero or more characters; `?` matches one character.
- Character sets: `[abc]`, `[a-z]`, `[!a-z]`, `[^a-z]` (`!` or `^` negates only
  at the start).
- `\` escapes the next character (including inside sets).
- A leading `]` in a set is literal; `-` is literal when not forming a range
  (so `[]-]` matches `]` or `-`).
- Reversed ranges, empty/unclosed sets, and trailing backslashes are parse
  errors.

### Regex rules

- Patterns automatically match the **entire line**—no `^` or `$` needed.
  Alternatives like `foo|bar` match `foo` or `bar`, never `foox` or `xbar`.
- Regex syntax comes from the engine bundled into your `mooncram` binary
  (updating the local MoonBit toolchain does not change an already-built
  `mooncram` executable).
- Write backslashes directly (e.g., `\.`).

| Expectation line | Example match | Meaning |
| --- | --- | --- |
| `item [0-9]+ (regex)` | `item 42` | One or more ASCII digits |
| `v[0-9]+\.[0-9]+\.[0-9]+ (regex)` | `v1.2.3` | Dotted numeric version |
| `status: (ok\|error) (regex)` | `status: ok` or `status: error` | Grouping and alternation |
| `colou?r (regex)` | `color` or `colour` | Optional character |
| `[A-Za-z_][A-Za-z0-9_]* (regex)` | `name_1` | ASCII identifier |
| `[[:digit:]]{2,4} (regex)` | `2026` | ASCII POSIX class with bounded repetition |

Unsupported regex features (use `mooncram check <file>` to validate patterns):

- Shorthands `\d`, `\s`, `\w` and their uppercase forms—use `[0-9]`,
  `[[:space:]]`, and `[A-Za-z0-9_]` instead (POSIX classes are ASCII-based).
- Lookahead, lookbehind, and backreferences.

## Paired `@STDOUT` and `@STDERR` assertions

Check both streams in a single execution by placing both markers in the case.

**`tests/streams.md`** *(omit the outer four-backtick `markdown` wrapper)*:

````markdown
```mooncram
$ moonx ./output.mbtx
@STDOUT
result
@STDERR (empty)

$ moonx ./output.mbtx --invalid
@STDOUT (ignore)
@STDERR
error: invalid argument
[2]
```
````

From `demo/`, `mooncram check tests/streams.md` prints `2 cases, 0 errors` and
`mooncram test tests/streams.md` prints `2 cases, 0 failed, 0 errors` (both
exit `0`).

### Paired-stream rules

- **Both markers required**: `@STDOUT` and `@STDERR` (case-sensitive) must each
  appear **exactly once**, in either order. Missing partners, duplicates,
  nonempty output before the first marker, or unknown marker annotations are
  parse errors.
- **Marker forms**: `@STDOUT` / `@STDERR` (plain section), followed optionally
  by ` (ignore)` or ` (empty)`. Recognition triggers only when the exact
  uppercase name is followed by end-of-line, space, or tab (`@stdout` and
  `@STDOUTish` are ordinary output). Escape literal marker-like lines with
  `"@STDOUT" (escaped)`.
- **Section semantics**:
  - **Plain section**: uses normal exact/glob/regex/escaped matchers and its own
    final `(no-eol)`. Zero lines in a plain section requires empty output.
  - **`(ignore)`**: skips content assertions (the stream is still captured and
    UTF-8-validated). Accepts no output lines.
  - **`(empty)`**: requires zero characters (even `\n` fails). Accepts no output
    lines.
- **Separators and exit code**: bare blank lines before the first marker or at
  the end of each section are separators (use `"" (escaped)` for trailing empty
  output lines; bare blanks *inside* a plain section followed by more output are
  real output). One optional `[N]` at the very end applies to the whole case.
- **Stream sources**: `@STDOUT` matches the last segment's stdout; `@STDERR`
  matches all segments' stderr concatenated in pipeline order (no timing
  comparison between stdout and stderr).
