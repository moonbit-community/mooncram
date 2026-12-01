///|
/// Discover Markdown files under `paths` and return sorted, deduplicated
/// canonical absolute paths.
///
/// Rules:
/// - Relative paths resolve against the current working directory.
/// - Selects regular files (and symlinks to regular files) whose encountered path
///   ends with case-sensitive `.md`.
/// - During directory traversal, skips hidden entries, dot-prefixed entries,
///   `_build`, and `target`, and never traverses directory symlinks.
/// - Explicitly supplied inputs are not filtered out by traversal skip names.
/// - An empty input array returns an empty array.
///
/// Raises `@diagnostic.Failure` with the failing input path on filesystem errors.
pub async fn discover(paths : Array[String]) -> Array[String] {
  let found : Map[String, Bool] = Map([])
  async fn visit(path : String) -> Unit {
    match @fs.kind(path, follow_symlink=false) {
      Directory =>
        for name in @fs.readdir(path, include_hidden=false, sort=true) {
          // Windows hidden attributes do not cover dot-prefixed entries.
          if name.has_prefix(".") || name == "_build" || name == "target" {
            continue
          }
          visit(resolve_from(path, name))
        }
      Regular => if path.has_suffix(".md") { found[@fs.realpath(path)] = true }
      SymLink =>
        if path.has_suffix(".md") && @fs.kind(path) == Regular {
          found[@fs.realpath(path)] = true
        }
      _ => ()
    }
  }
  for path in paths {
    visit(@path.Path(path).resolve().to_string()) catch {
      @os_error.OsError::_ | @path.ResolveError::_ as e =>
        raise @diagnostic.context(
          @diagnostic.wrap(e, "failed to discover Markdown files"),
          file=path,
        )
      e => raise e
    }
  }
  let files = found.keys().to_array()
  files.sort()
  files
}

///|
/// Atomically replace a Markdown file with `updated` after verifying it still
/// matches `source`.
///
/// Writes and syncs a sibling temporary file in the same directory, re-reads
/// `path` to confirm no concurrent modification occurred, and renames the temp
/// file into place (cleaning up the temp file on both success and failure).
///
/// Limitations:
/// - Detects edits made before rename, but is not a filesystem lock.
/// - Replaces the target with new-file permissions (`0644` subject to umask on
///   Unix) without preserving original inode, permissions, or extended metadata.
///
/// Raises `@diagnostic.Failure` on content mismatch and propagates OS/IO errors.
pub async fn write_document(
  path : String,
  source : String,
  updated : String,
) -> Unit {
  // Allocate on the same filesystem so the final rename is atomic. The source
  // comparison is made immediately before replacement to detect edits made
  // by commands or by a user while tests were running.
  let directory = @path.Path(path).dirname().to_string()
  let (temp, file) = create_sibling_temp(directory)
  defer (@fs.remove(temp, allow_missing=true) catch {
    @os_error.OsError::_ => ()
    e => raise e
  })
  {
    defer file.close()
    file.text.write(updated)
    file.sync()
  }
  let current = @utf8.decode(@fs.read_binary(path))
  if current != source {
    raise @diagnostic.failure(
      "source changed during execution; refusing to update \{path}",
    )
  }
  @fs.rename(temp, path, replace=true)
}

///|
async fn create_sibling_temp(directory : String) -> (String, @fs.File) {
  let stamp = @env.now()
  for attempt in 0..<100 {
    let name = resolve_from(directory, ".mooncram-\{stamp}-\{attempt}.tmp")
    try @fs.open(name, mode=WriteOnly, create_mode=CreateNew) catch {
      @os_error.OsError(AlreadyExists, ..) => ()
      e => raise e
    } noraise {
      file => return (name, file)
    }
  }
  raise @diagnostic.failure(
    "cannot create a temporary file beside the Markdown document",
  )
}
