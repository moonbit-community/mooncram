///|
fn json_type(value : Json) -> String {
  match value {
    Null => "null"
    True | False => "boolean"
    Number(_) => "number"
    String(_) => "string"
    Array(_) => "array"
    Object(_) => "object"
  }
}

///|
/// Decode a JSON string literal for an `(escaped)` expectation line.
/// Rejects non-string JSON values and decoded strings containing LF (`\n`).
fn parse_escaped(encoded : String, row : Int32) -> String raise {
  let value = @json.parse(encoded) catch {
    e =>
      raise @diagnostic.with_input(
        @diagnostic.wrap(e, "invalid JSON in (escaped) output"),
        0,
        encoded.length(),
        row~,
      )
  }
  let mut start = 0
  let mut end = encoded.length()
  while start < end && encoded[start] is (' ' | '\t' | '\r' | '\n') {
    start += 1
  }
  while end > start && encoded[end - 1] is (' ' | '\t' | '\r' | '\n') {
    end -= 1
  }
  guard value is String(text) else {
    raise @diagnostic.with_input(
      @diagnostic.failure(
        "(escaped) requires a JSON string, got " + json_type(value),
      ),
      start,
      end,
      row~,
    )
  }
  if text.contains("\n") {
    raise @diagnostic.with_input(
      @diagnostic.failure("an escaped output line cannot contain LF"),
      start,
      end,
      row~,
    )
  }
  text
}
