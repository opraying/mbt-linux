///|
/// Generate per-package `<Pkg>/README.md` (`--readmes` and during `generate`).

///|
pub fn package_readme(cfg : TranslationConfig, ns_name : String) -> String {
  let title = if ns_name.is_empty() { cfg.pkg } else { ns_name }
  let docs = if cfg.docs_base.is_empty() {
    ""
  } else {
    "\nOfficial API reference: [\{title} documentation](\{cfg.docs_base}).\n"
  }
  let soname = if cfg.soname.is_empty() {
    ""
  } else {
    "\nNative shared library: `\{cfg.soname}`.\n"
  }
  "# \{cfg.pkg}\n\nGenerated MoonBit bindings for `\{title}` (via `LinuxTools` from `\{cfg.gir}`).\n\{docs}\{soname}\nPart of [opraying/linux](../README.md). Do not edit `*.generated.{c,mbt}` or this README by hand.\n"
}

///|
pub fn write_package_readme(cfg : TranslationConfig, ns_name : String) -> Unit {
  let path = "\{cfg.pkg}/README.md"
  let content = package_readme(cfg, ns_name)
  match read_utf8_file(path) {
    Ok(cur) => if cur == content { return }
    Err(_) => ()
  }
  ignore(write_utf8_file(path, content))
}
