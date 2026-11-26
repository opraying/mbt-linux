///|
/// Per-package `translation-config.toml` parser (mirrors Win32Tools/Objc2Tools).

///|
pub struct BoxedOverride {
  copy_fn : String
  free_fn : String
}

///|
pub struct TranslationConfig {
  pkg : String
  mut gir : String
  mut stem : String
  mut soname : String
  mut lazy_dlopen : String
  mut docs_base : String
  mut docs_style : String
  mut max_version : String
  mut skip_deprecated : Bool
  mut allow_experimental_packages : Bool
  pkg_config : Array[String]
  required_crates : Array[String]
  extra_stubs : Array[String]
  extra_imports : Array[String]
  allowlist : Map[String, Bool]
  keep : Map[String, Bool]
  skiplist : Map[String, Bool]
  renames : Map[String, String]
  nogil : Map[String, Bool]
  boxed : Map[String, BoxedOverride]
  value_structs : Map[String, Bool]
  nonnull : Map[String, Bool]
}

///|
pub fn empty_config(pkg : String) -> TranslationConfig {
  {
    pkg,
    gir: "",
    stem: "",
    soname: "",
    lazy_dlopen: "",
    docs_base: "",
    docs_style: "",
    max_version: "",
    skip_deprecated: false,
    allow_experimental_packages: false,
    pkg_config: [],
    required_crates: [],
    extra_stubs: [],
    extra_imports: [],
    allowlist: Map([]),
    keep: Map([]),
    skiplist: Map([]),
    renames: Map([]),
    nogil: Map([]),
    boxed: Map([]),
    value_structs: Map([]),
    nonnull: Map([]),
  }
}

///|
fn strip_toml_comment(line : String) -> String {
  let mut in_str = false
  let mut esc = false
  let buf = StringBuilder()
  for ch in line {
    if in_str {
      buf.write_char(ch)
      if esc {
        esc = false
      } else if ch == '\\' {
        esc = true
      } else if ch == '"' {
        in_str = false
      }
    } else if ch == '#' {
      break
    } else {
      if ch == '"' {
        in_str = true
      }
      buf.write_char(ch)
    }
  }
  buf.to_string().trim().to_owned()
}

///|
fn unquote(s : String) -> String {
  let t = s.trim()
  if t.length() >= 2 && t.has_prefix("\"") && t.has_suffix("\"") {
    t[1:t.length() - 1].to_owned()
  } else {
    t.to_owned()
  }
}

///|
fn parse_str_array(raw : String) -> Array[String] {
  let out : Array[String] = []
  let mut cur : StringBuilder? = None
  let mut esc = false
  for ch in raw {
    match cur {
      None => if ch == '"' { cur = Some(StringBuilder()) }
      Some(b) =>
        if esc {
          b.write_char(ch)
          esc = false
        } else if ch == '\\' {
          esc = true
        } else if ch == '"' {
          out.push(b.to_string())
          cur = None
        } else {
          b.write_char(ch)
        }
    }
  }
  out
}

///|
/// Parse a package's `translation-config.toml`.
pub fn parse_config(
  pkg : String,
  text : String,
) -> Result[TranslationConfig, String] {
  let cfg = empty_config(pkg)
  let lines = text.split("\n").to_array()
  let mut section = ""
  let mut i = 0
  while i < lines.length() {
    let line = strip_toml_comment(lines[i].to_owned())
    i += 1
    if line.is_empty() {
      continue
    }
    if line.has_prefix("[") && line.has_suffix("]") {
      section = line[1:line.length() - 1].trim().to_owned()
      continue
    }
    match line.split_once("=") {
      None =>
        return Err("\{pkg}/translation-config.toml: invalid line: \{line}")
      Some((k_raw, v_raw)) => {
        let key = unquote(k_raw.to_owned())
        let mut val = v_raw.trim().to_owned()
        // Collect multiline `[ ... ]` arrays.
        if val.has_prefix("[") && !val.contains("]") {
          let buf = StringBuilder()
          buf.write_string(val)
          while i < lines.length() {
            let nxt = strip_toml_comment(lines[i].to_owned())
            i += 1
            buf.write_char(' ')
            buf.write_string(nxt)
            if nxt.contains("]") {
              break
            }
          }
          val = buf.to_string()
        }
        if section == "" {
          if key == "gir" {
            cfg.gir = unquote(val)
          } else if key == "stem" {
            cfg.stem = unquote(val)
          } else if key == "soname" {
            cfg.soname = unquote(val)
          } else if key == "lazy_dlopen" {
            cfg.lazy_dlopen = unquote(val)
          } else if key == "docs_base" {
            cfg.docs_base = unquote(val)
          } else if key == "docs_style" {
            cfg.docs_style = unquote(val)
          } else if key == "max_version" {
            cfg.max_version = unquote(val)
          } else if key == "skip_deprecated" {
            cfg.skip_deprecated = val == "true"
          } else if key == "allow_experimental_packages" ||
            key == "allow-experimental-packages" {
            cfg.allow_experimental_packages = val == "true"
          } else if key == "pkg_config" {
            for item in parse_str_array(val) {
              cfg.pkg_config.push(item)
            }
          } else if key == "extra_stubs" || key == "extra-stubs" {
            for item in parse_str_array(val) {
              cfg.extra_stubs.push(item)
            }
          } else if key == "extra_imports" || key == "extra-imports" {
            for item in parse_str_array(val) {
              cfg.extra_imports.push(item)
            }
          } else if key == "required-crates" || key == "required_crates" {
            for item in parse_str_array(val) {
              cfg.required_crates.push(item)
            }
          }
        } else if section == "allowlist" {
          if key == "names" && val.has_prefix("[") {
            for item in parse_str_array(val) {
              cfg.allowlist.set(item, true)
            }
          } else if val == "true" {
            cfg.allowlist.set(key, true)
          }
        } else if section == "keep" {
          if key == "names" && val.has_prefix("[") {
            for item in parse_str_array(val) {
              cfg.keep.set(item, true)
            }
          } else if val == "true" {
            cfg.keep.set(key, true)
          }
        } else if section == "skiplist" {
          if key == "names" && val.has_prefix("[") {
            for item in parse_str_array(val) {
              cfg.skiplist.set(item, true)
            }
          } else if val == "true" {
            cfg.skiplist.set(key, true)
          }
        } else if section == "rename" {
          cfg.renames.set(key, unquote(val))
        } else if section == "nogil" {
          if val == "true" {
            cfg.nogil.set(key, true)
          }
        } else if section == "nonnull" {
          // `"Owner::method" = true` (every nullable param) or
          // `"Owner::method:param" = true` (one param): emit as non-optional.
          if key == "names" && val.has_prefix("[") {
            for item in parse_str_array(val) {
              cfg.nonnull.set(item, true)
            }
          } else if val == "true" {
            cfg.nonnull.set(key, true)
          }
        } else if section == "value_structs" {
          if val == "true" {
            cfg.value_structs.set(key, true)
          }
        } else if section == "boxed" {
          // `{ copy = "fn", free = "fn" }` or `"copy_fn:free_fn"`
          let pair = parse_str_array(val)
          if pair.length() >= 2 {
            cfg.boxed.set(key, { copy_fn: pair[0], free_fn: pair[1], })
          } else {
            let s = unquote(val)
            match s.split_once(":") {
              Some((c, f)) =>
                cfg.boxed.set(key, {
                  copy_fn: c.to_owned(),
                  free_fn: f.to_owned(),
                })
              None => cfg.boxed.set(key, { copy_fn: "", free_fn: s, })
            }
          }
        }
      }
    }
  }
  if cfg.stem.is_empty() {
    cfg.stem = pkg.to_lower()
  }
  Ok(cfg)
}

///|
/// List every `<Pkg>/translation-config.toml` sorted by package name.
pub fn discover_configs() -> Array[TranslationConfig] {
  let out : Array[TranslationConfig] = []
  for entry in list_dir(".") {
    if entry.has_prefix(".") ||
      entry == "generated" ||
      entry == "reference" ||
      entry == "metadata" ||
      entry == "scripts" ||
      entry == "examples" ||
      entry == "LinuxRuntime" ||
      entry == "LinuxTools" {
      continue
    }
    let path = "\{entry}/translation-config.toml"
    if file_exists(path) {
      match read_utf8_file(path) {
        Ok(text) =>
          match parse_config(entry, text) {
            Ok(cfg) => out.push(cfg)
            Err(e) => abort(e)
          }
        Err(e) => abort(e)
      }
    }
  }
  out
}
