///|
priv enum Subcommand {
  Test
  Update(dry_run~ : Bool)
  Check
}

///|
priv struct Cli {
  command : Subcommand
  paths : Array[String]
  target : String
  release : Bool
  timeout_ms : Int32
  color : String
}

///|
priv enum CliCommand {
  Run(Cli)
  DocsList
  DocsShow(String)
}

///|
/// Parse a strictly positive ASCII decimal `Int32` for `--timeout-ms`.
fn positive_int(text : String) -> Int32 raise {
  if text.is_empty() || !text.iter().all(c => c >= '0' && c <= '9') {
    raise @diagnostic.failure(
      "--timeout-ms must be an integer in 1..2147483647; got '\{text}'",
    )
  }
  let value = @string.parse_int(text) catch {
    _ =>
      raise @diagnostic.failure(
        "--timeout-ms must be an integer in 1..2147483647; got '\{text}' (out of range)",
      )
  }
  if value <= 0 {
    raise @diagnostic.failure(
      "--timeout-ms must be an integer in 1..2147483647; got '\{text}'",
    )
  }
  value
}

///|
fn validate_target(target : String) -> Unit raise {
  if target != "wasm" && target != "native" {
    raise @diagnostic.failure(
      "--target must be wasm or native; got '\{target}'",
    )
  }
}

///|
/// Build shared case options; `execution=false` omits target and timeout for `check`.
fn case_options(execution~ : Bool = true) -> Array[@argparse.OptionArg] {
  let options = []
  if execution {
    options.push(
      @argparse.OptionArg(
        "target",
        long="target",
        default_values=["wasm"],
        about="Package target: wasm or native",
      ),
    )
    options.push(
      @argparse.OptionArg(
        "timeout-ms",
        long="timeout-ms",
        default_values=["60000"],
        about="Per-case time limit, including build",
      ),
    )
  }
  options.push(
    @argparse.OptionArg(
      "color",
      long="color",
      default_values=["auto"],
      about="Report color: auto, always, never",
    ),
  )
  options
}

///|
fn cli_command() -> @argparse.Command {
  let paths = @argparse.PositionArg(
    "paths",
    about="Markdown files or directories (default: .)",
    num_args=@argparse.ValueRange(lower=0),
  )
  let release = @argparse.FlagArg(
    "release",
    long="release",
    about="Build local packages and scripts in release mode",
  )
  @argparse.Command(
    "mooncram",
    about="Run MoonBit command examples in Markdown mooncram fences.",
    version=MODULE_VERSION,
    subcommand_required=true,
    subcommands=[
      @argparse.Command(
        "docs",
        about="Print embedded mooncram documentation",
        arg_required_else_help=true,
        flags=[
          @argparse.FlagArg(
            "list",
            long="list",
            about="List available document names and summaries",
          ),
        ],
        positionals=[
          @argparse.PositionArg(
            "doc-name",
            about="Document name from docs --list (case-sensitive)",
            num_args=@argparse.ValueRange(lower=0, upper=1),
          ),
        ],
      ),
      @argparse.Command(
        "check",
        about="Validate examples and local targets without execution",
        options=case_options(execution=false),
        positionals=[paths],
      ),
      @argparse.Command(
        "test",
        about="Check command output and exit status",
        options=case_options(),
        flags=[release],
        positionals=[paths],
      ),
      @argparse.Command(
        "update",
        about="Update and normalize expectations, including passing cases",
        options=case_options(),
        positionals=[paths],
        flags=[
          release,
          @argparse.FlagArg(
            "dry-run",
            long="dry-run",
            about="Show document diffs without writing",
          ),
        ],
      ),
    ],
  )
}

///|
/// Parse raw CLI arguments into a validated `CliCommand`.
fn parse_cli(args : Array[String]) -> CliCommand raise {
  // argparse surfaces user-ready errors via a private error type; convert them
  // into `@diagnostic.Failure` so `run` handles them uniformly.
  let matches = cli_command().parse(argv=args) catch {
    e => raise @diagnostic.failure(e.to_string())
  }
  let (name, sub) = matches.subcommand.unwrap()
  if name == "docs" {
    return parse_docs_cli(sub)
  }
  let target = if name == "check" { "wasm" } else { sub.values["target"][0] }
  validate_target(target)
  let timeout_ms = if name == "check" {
    60000
  } else {
    positive_int(sub.values["timeout-ms"][0])
  }
  let color = sub.values["color"][0]
  if color != "auto" && color != "always" && color != "never" {
    raise @diagnostic.failure(
      "--color must be auto, always, or never; got '\{color}'",
    )
  }
  let paths = sub.values.get("paths").unwrap_or([])
  Run({
    command: match name {
      "check" => Check
      "update" => Update(dry_run=sub.flags.get("dry-run").unwrap_or(false))
      _ => Test
    },
    paths: if paths.is_empty() {
      ["."]
    } else {
      paths
    },
    target,
    release: sub.flags.get("release").unwrap_or(false),
    timeout_ms,
    color,
  })
}
