# Error isolation and safe file replacement

## Document-level error isolation

How errors affect execution and updates within a document vs. across documents:

- **Parse or declaration errors**: prevent every case in that document from
  running or updating.
- **Per-case execution errors**: after a build, target-resolution, timeout, or
  execution error, later cases in the same document still run—but **all**
  expectation edits and dry-run document diffs for that document are suppressed.
  If any case in that document was captured for update, mooncram also writes to
  stderr:
  ```text
  Not updating <canonical-file>: execution errors in this document
  ```
- **Across documents**: errors in one document never stop other discovered
  documents from running or updating, and never roll back earlier document
  updates or program filesystem side effects.

## Safe atomic file replacement

Before overwriting a changed Markdown file, mooncram writes and syncs a sibling
temporary file in the same directory, then checks that the original file on disk
still matches the exact content read before execution:

- **Concurrent edit protection**: if another process or a tested command
  modified the Markdown file during execution, mooncram refuses to overwrite it
  and reports:
  ```text
  source changed during execution; refusing to update <path>
  ```
- **Per-file atomicity**: replacement uses an atomic rename per file. Updates
  across multiple documents are not a multi-file transaction.
- **Not a filesystem lock**: the content check catches edits before rename, but
  a narrow race window still exists between checking and renaming.
- **Symlinks and metadata**: file symlinks are resolved to their canonical
  target during discovery, so updates replace the canonical file. Original
  permissions, inode identity, hard links, and extended metadata are not
  preserved. On Unix, the replacement file gets new-file permissions (`0644`
  subject to umask); this Unix permission rule does not apply on Windows.
