# File discovery and execution order

File discovery completes in full before any Markdown file is read or any test
case runs.

## How files are discovered

1. Resolve every supplied path against mooncram's startup directory (defaulting
   to `.` when no paths are given).
2. Recursively traverse real directories. While enumerating directory entries,
   skip:
   - Entries starting with `.`
   - Entries marked hidden by the filesystem (including Windows hidden
     attributes)
   - Entries named exactly `_build` or `target`
3. Select regular files whose encountered path ends with the case-sensitive
   suffix `.md`. A directly supplied regular file with any other suffix is
   ignored.
4. For symlinks whose encountered path ends in `.md`, include the target if it
   resolves to a regular file. Directory symlinks are never traversed.
5. Resolve every selected file to its canonical absolute path, deduplicate by
   canonical path, and sort lexicographically.

## Exclusions and symlink edge cases

- **Explicit inputs bypass traversal exclusions**: passing a hidden file, a
  hidden directory, `_build`, or `target` directly on the command line is not
  rejected by name; its entries inside still follow normal traversal rules.
- **Suffix checks use the encountered path**: a symlink named `alias.md`
  pointing to a regular file with another extension is still selected.
- **Canonical deduplication**: deduplication compares canonical absolute paths,
  not file contents or inode numbers.
- **Discovery errors abort immediately**: any missing input path, unreadable
  directory, or broken `.md` symlink stops the run with exit status `2` before
  any file executes.

## Execution order and isolation

- **Document order**: documents are processed in sorted canonical-path order,
  regardless of argument order on the command line.
- **Case order**: cases within each document execute serially from top to
  bottom. Files created or modified by earlier cases remain visible to later
  cases.
- **Pipeline concurrency**: segments within the same pipeline run concurrently.
- **Process context**: each process starts in its block's working directory
  (the canonical document's parent directory by default, or its `#cwd`) and
  inherits mooncram's environment plus any segment-level assignments.

## Documents without cases

A Markdown file with zero test cases is allowed as long as other discovered
documents contain cases. If an entire run attempts zero cases and records zero
errors, mooncram writes `ERROR no mooncram cases found` to stderr, prints no
summary line, and exits `2`.
