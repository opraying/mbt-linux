///|
/// Generate per-package `<Pkg>/README.md` (`--readmes` and during `generate`).
/// Template (API_CONSISTENCY.md D11): title, one-line purpose, floor line,
/// key types, official docs link, "Part of opraying/linux. Do not edit".

///|
/// Up to six "key types" of a resolved package: the non-interface classes and
/// records with the most methods, listed alphabetically.
pub fn readme_key_types(res : ResolvedPackage) -> Array[String] {
  let scored : Array[(Int32, String)] = []
  for cl in res.classes {
    if !cl.is_interface {
      scored.push((cl.methods.length() + cl.constructors.length(), cl.name))
    }
  }
  for rec in res.records {
    scored.push((rec.methods.length() + rec.constructors.length(), rec.name))
  }
  scored.sort_by(fn(a, b) {
    if a.0 != b.0 {
      b.0.compare(a.0)
    } else {
      a.1.compare(b.1)
    }
  })
  let out : Array[String] = []
  for s in scored {
    if out.length() >= 6 || s.0 == 0 {
      break
    }
    out.push(s.1)
  }
  out.sort()
  out
}

///|
pub fn package_readme(
  cfg : TranslationConfig,
  ns_name : String,
  key_types : Array[String],
) -> String {
  let title = if ns_name.is_empty() { cfg.pkg } else { ns_name }
  let floor = if cfg.max_version.is_empty() {
    ""
  } else {
    let lib = if cfg.soname.is_empty() { "" } else { " (`\{cfg.soname}`)" }
    "\nRequires \{title} ≥ \{cfg.max_version}\{lib} at run time. This is the compile-time floor: nothing newer is emitted, so there are no runtime availability guards.\n"
  }
  let keys = if key_types.is_empty() {
    ""
  } else {
    let ks : Array[String] = []
    for k in key_types {
      ks.push("`\{k}`")
    }
    "\nKey types: \{ks.join(", ")}.\n"
  }
  let docs = if cfg.docs_base.is_empty() {
    ""
  } else {
    "\nOfficial API reference: [\{title} documentation](\{cfg.docs_base}).\n"
  }
  "# \{cfg.pkg}\n\nGenerated MoonBit bindings for `\{title}` (via `LinuxTools` from `\{cfg.gir}`).\n\{floor}\{keys}\{docs}\nPart of [opraying/linux](../README.md). Do not edit `*.generated.{c,mbt}` or this README by hand.\n"
}

///|
pub fn write_package_readme(
  cfg : TranslationConfig,
  ns_name : String,
  key_types : Array[String],
) -> Unit {
  let path = "\{cfg.pkg}/README.md"
  let content = package_readme(cfg, ns_name, key_types)
  match read_utf8_file(path) {
    Ok(cur) => if cur == content { return }
    Err(_) => ()
  }
  ignore(write_utf8_file(path, content))
}
