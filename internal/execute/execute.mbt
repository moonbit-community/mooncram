///|
/// Build and execute one parsed case using its validated document context.
///
/// `target` must be `"wasm"` or `"native"` and applies to local packages.
/// Scripts and remote tools always run as Wasm. `release` selects release
/// builds for local packages and scripts. `timeout_ms` is the positive
/// deadline for toolchain/target resolution, builds, remote fetching and execution.
/// `toolchain` is shared by every case in this CLI invocation.
///
/// Every local segment finishes its build preflight before tested programs
/// start. Segments run concurrently, inheriting the process environment with
/// segment assignments applied. The first segment receives EOF; subsequent
/// segments receive raw bytes through OS pipes.
///
/// Returns final stdout and per-segment stderr (concatenated in segment order),
/// both decoded as UTF-8 with CRLF normalized. The exit code is the rightmost
/// nonzero segment status, or zero. Ordinary nonzero statuses are returned for
/// assertion; remote statuses 255 and -1 raise `@diagnostic.Failure`.
///
/// Resolution, build, startup, UTF-8 capture and timeout errors propagate.
/// Failure cancels and reaps directly managed children. Commands run in the
/// case's working directory and can modify files; no isolation is provided.
/// `case` and `context` must come from the same parsed/validated document.
pub async fn execute_case(
  case : @markdown.Case,
  context : @resolve.DocumentContext,
  toolchain~ : Toolchain,
  target~ : String,
  release~ : Bool = false,
  timeout_ms~ : Int32,
) -> @output.Captured {
  let cwd = context.cwd_for(case)
  let progress = Progress::new(cwd)
  let result = @async.with_timeout_opt(timeout_ms, () => {
    let commands = []
    // Every local build succeeds before any tested program starts.
    for i, segment in case.pipeline {
      progress.phase = "resolve"
      progress.segment = Some(
        segment_label(i, case.pipeline.length(), segment.argv[1]),
      )
      progress.tool = None
      progress.pending = []
      progress.logs = []
      let resolved = context.resolve_target(case, segment.argv[1])
      let command = prepare_command(
        segment.argv,
        cwd,
        resolved,
        toolchain~,
        target~,
        release~,
        extra_env=segment.extra_env,
        progress~,
      )
      commands.push(command)
    }
    capture_pipeline(commands, cwd, progress~)
  }) catch {
    @diagnostic.Failure(_) | @os_error.OsError::_ as e =>
      raise progress.report(e)
    e => raise e
  }
  if result is Some(actual) {
    actual
  } else {
    raise progress.report(
      @diagnostic.failure("timed out after \{timeout_ms} ms (including build)"),
    )
  }
}

///|
async fn prepare_command(
  argv : Array[String],
  cwd : String,
  resolved : @resolve.ResolvedTarget,
  toolchain~ : Toolchain,
  target~ : String,
  release~ : Bool,
  extra_env~ : Map[String, String],
  progress~ : Progress,
) -> Command {
  let tools = toolchain.resolve(progress)
  let args = argv[2:].to_owned()
  match resolved {
    Remote(coordinate) =>
      {
        label: argv[1],
        program: tools.tool("moonx"),
        extra_env,
        args: ["--target", "wasm", coordinate, "--"] + args,
        remote: Some(coordinate),
      }
    Script(executable) => {
      // Run the prebuilt Wasm directly, keeping build failures separate from
      // program statuses without entering the build flow again.
      let artifact = build_artifact(
        ["run", "--build-only", "--target", "wasm"],
        executable,
        cwd,
        tools~,
        release~,
        extra_env~,
        progress~,
      )
      {
        label: argv[1],
        program: tools.tool("moonrun"),
        extra_env,
        remote: None,
        args: [artifact, "--"] + args,
      }
    }
    Package(module_root, package_path) => {
      let artifact = build_artifact(
        ["-C", module_root, "run", "--build-only", "--target", target],
        package_path,
        cwd,
        tools~,
        release~,
        extra_env~,
        progress~,
      )
      if target == "wasm" {
        {
          label: argv[1],
          program: tools.tool("moonrun"),
          extra_env,
          remote: None,
          args: [artifact, "--"] + args,
        }
      } else {
        { label: argv[1], program: artifact, extra_env, remote: None, args, }
      }
    }
  }
}

///|
async fn build_artifact(
  args : Array[String],
  target_path : String,
  cwd : String,
  tools~ : ResolvedToolchain,
  release~ : Bool,
  extra_env~ : Map[String, String],
  progress~ : Progress,
) -> String {
  if release {
    args.push("--release")
  }
  args.push(target_path)
  progress.phase = "build"
  progress.tool = Some(tools.moon)
  let build = capture_pipeline(
    [{ label: "moon", program: tools.moon, extra_env, args, remote: None, }],
    cwd,
    progress~,
    building=true,
  )
  if build.exit_code != 0 {
    raise @diagnostic.failure("build failed (exit \{build.exit_code})")
  }
  let artifact = parse_artifact(build.output) catch {
    @diagnostic.Failure(_) as e => raise progress.remember(e)
    e => raise e
  }
  progress.logs = []
  @files.resolve_from(cwd, artifact)
}

///|
fn parse_artifact(output : String) -> String raise {
  let value = @json.parse(output) catch {
    _ => raise @diagnostic.failure("moon returned invalid build artifact JSON")
  }
  match value {
    { "artifacts_path": [String(path)], .. } => path
    _ =>
      raise @diagnostic.failure(
        "moon must return exactly one artifacts_path entry",
      )
  }
}
