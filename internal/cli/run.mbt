///|
/// Parse CLI arguments and run `docs`, `check`, `test`, or `update`.
///
/// `args` should omit the executable name (`argv[0]`). Paths default to `.`,
/// and execution commands default to Wasm, debug builds, and a 60000 ms
/// per-case timeout. Normal reports and summaries go to stdout; errors go to
/// stderr.
///
/// Subcommands:
/// - `docs`: list or print embedded documentation without touching project files.
/// - `check`: validate syntax, declarations, and local targets without running tools.
/// - `test`: build and execute cases, reporting assertion mismatches.
/// - `update`: execute cases and rewrite changed documents unless `--dry-run` is set
///   (dry runs still execute commands and may produce side effects).
///
/// Exit codes:
/// - `0`: success (including `update` and `--dry-run` even when mismatches occur).
/// - `1`: `test` found assertion failures and no errors.
/// - `2`: invalid arguments, parse/validation/execution/filesystem errors, or no cases found.
///
/// Document and case errors are reported while later documents and cases
/// continue. Help/version requests handled by `@argparse` may exit directly.
/// Diagnostic and OS errors are caught and converted to exit code `2`; async
/// stdio write errors may still propagate.
pub async fn run(args : Array[String]) -> Int32 {
  try {
    match parse_cli(args) {
      Run(cli) => run_cli(cli)
      DocsList => {
        @stdio.stdout.text.write(render_docs_list() + "\n")
        0
      }
      DocsShow(name) => {
        @stdio.stdout.text.write(render_doc_body(name))
        0
      }
    }
  } catch {
    @diagnostic.Failure(_) | @os_error.OsError::_ as e => {
      @stdio.stderr.text.write(@diagnostic.render(e))
      2
    }
    e => raise e
  }
}
