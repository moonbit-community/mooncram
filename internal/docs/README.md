# Embedded CLI documentation

[中文](README_CN.md)

This package embeds the English reference topics served by `mooncram docs --list`
and `mooncram docs <document-name>`. These guides are written for mooncram CLI
users who may not have access to this repository or its source code.

## Writing guidelines

Focus on behavior that users can directly observe and verify through the CLI:

- **Commands and syntax**: subcommands, options, defaults, prerequisites, and
  Markdown/command formats.
- **Observable outcomes**: path and working-directory resolution, stdout/stderr,
  exit codes, diagnostics, and file modifications.
- **Self-contained examples**: list required files, tools, and working
  directories explicitly rather than relying on unspoken repository setup.
- **Practical boundaries**: explain edge cases and limitations alongside ways to
  verify the behavior or recover from failures.

Keep internal implementation details (types, helper functions, call chains) in
code comments unless they directly explain a user-visible consequence.

## Maintaining embedded docs

1. Edit the Markdown source files under [`mdfiles/`](mdfiles/) (both English
   `<topic>.md` and Chinese `<topic>_CN.md`).
2. Do **not** edit the generated `.mbt` files directly—the `embed` build rules
   in [`moon.pkg`](moon.pkg) regenerate them from the English sources in
   `mdfiles/`.
3. Topic names, list summaries, and embedded constants are registered in
   [`export.mbt`](export.mbt).
4. After editing, run `moon check`, `moon test`, and `node e2etests/integration.mjs`
   to regenerate `.mbt` files and verify that embedded docs and runnable examples
   stay in sync with CLI behavior.
