///|
/// Emit-stamp cache under `_cache/emit-stamps/<Pkg>.stamp`.
/// Bump `EMIT_SCHEMA` whenever emitter output format changes.

///|
pub const EMIT_SCHEMA : String = "22"

///|
fn stamp_path(pkg : String) -> String {
  "_cache/emit-stamps/\{pkg}.stamp"
}

///|
pub fn compute_stamp(
  cfg : TranslationConfig,
  config_text : String,
  gir_paths : Array[String],
) -> String {
  let buf = StringBuilder()
  buf.write_string("schema=")
  buf.write_string(EMIT_SCHEMA)
  buf.write_char('\n')
  buf.write_string("pkg=")
  buf.write_string(cfg.pkg)
  buf.write_char('\n')
  buf.write_string("config_len=")
  buf.write_string(config_text.length().to_string())
  buf.write_char('\n')
  buf.write_string(config_text)
  buf.write_string("\n---girs---\n")
  let sorted = gir_paths.copy()
  sorted.sort()
  for g in sorted {
    buf.write_string(g)
    buf.write_char('=')
    buf.write_string(file_fingerprint(g))
    buf.write_char('\n')
  }
  buf.to_string()
}

///|
pub fn stamp_matches(pkg : String, expected : String) -> Bool {
  let sp = stamp_path(pkg)
  if !file_exists(sp) {
    return false
  }
  match read_utf8_file(sp) {
    Ok(cur) => cur == expected
    Err(_) => false
  }
}

///|
pub fn write_stamp(pkg : String, stamp : String) -> Unit {
  mkdir_p("_cache/emit-stamps")
  ignore(write_utf8_file(stamp_path(pkg), stamp))
}
