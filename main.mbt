///|
/// Entry point for the `mooncram` CLI; forwards arguments after argv[0] to `@cli.run`.
async fn main {
  @env.exit(@cli.run(@env.args()[1:].to_owned()))
}
