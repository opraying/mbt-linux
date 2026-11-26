///|
fn[T] die(msg : String) -> T {
  println("error: \{msg}")
  abort(msg)
}

///|
fn read_module_name() -> String {
  match read_utf8_file("moon.mod") {
    Ok(text) =>
      for raw in text.split("\n") {
        let line = raw.trim()
        if line.has_prefix("name") {
          match line.split_once("=") {
            Some((_, rhs)) => {
              let t = rhs.trim()
              if t.length() >= 2 && t.has_prefix("\"") && t.has_suffix("\"") {
                return t[1:t.length() - 1].to_owned()
              }
            }
            None => ()
          }
        }
      }
    Err(_) => ()
  }
  "opraying/linux"
}

///|
/// Topological order of configured packages from `required-crates`.
fn topo_order(configs : Array[TranslationConfig]) -> Array[TranslationConfig] {
  let by_pkg : Map[String, TranslationConfig] = Map([])
  for c in configs {
    by_pkg.set(c.pkg, c)
  }
  let state : Map[String, Int32] = Map([]) // 1=visiting, 2=done
  let out : Array[TranslationConfig] = []
  fn visit(p : String) -> Unit {
    match state.get(p) {
      Some(2) => return
      Some(1) => die("dependency cycle involving \{p}")
      _ => ()
    }
    state.set(p, 1)
    match by_pkg.get(p) {
      Some(cfg) => {
        for dep in cfg.required_crates {
          visit(dep)
        }
        state.set(p, 2)
        out.push(cfg)
      }
      None => state.set(p, 2)
    }
  }
  for c in configs {
    visit(c.pkg)
  }
  out
}

///|
/// Expand `targets` with forward `required-crates` when `--with-deps` is set.
fn expand_targets(
  configs : Array[TranslationConfig],
  targets : Array[String],
  with_deps : Bool,
) -> Array[String] {
  if targets.is_empty() {
    let all : Array[String] = []
    for c in configs {
      all.push(c.pkg)
    }
    return all
  }
  let by_pkg : Map[String, TranslationConfig] = Map([])
  for c in configs {
    by_pkg.set(c.pkg, c)
  }
  let wanted : Map[String, Bool] = Map([])
  let queue : Array[String] = []
  for t in targets {
    if !by_pkg.contains(t) {
      die("unknown package: \{t} (no \{t}/translation-config.toml)")
    }
    if !wanted.contains(t) {
      wanted.set(t, true)
      queue.push(t)
    }
  }
  if with_deps {
    while queue.length() > 0 {
      let cur = queue.pop().unwrap()
      match by_pkg.get(cur) {
        Some(cfg) =>
          for dep in cfg.required_crates {
            if !wanted.contains(dep) {
              wanted.set(dep, true)
              queue.push(dep)
            }
          }
        None => ()
      }
    }
  }
  let ordered : Array[String] = []
  for c in configs {
    if wanted.contains(c.pkg) {
      ordered.push(c.pkg)
    }
  }
  ordered
}

///|
/// Merge existing `for "test"` / `for "wbtest"` import blocks if present.
fn preserve_test_blocks(existing_moon_pkg : String) -> String {
  let buf = StringBuilder()
  let lines = existing_moon_pkg.split("\n").to_array()
  let mut i = 0
  while i < lines.length() {
    let l = lines[i].to_owned()
    let tr = l.trim()
    if tr.has_prefix("import") && tr.contains("{") {
      let block = StringBuilder()
      block.write_string(l)
      block.write_char('\n')
      let mut j = i + 1
      let mut is_test_block = false
      while j < lines.length() {
        let bl = lines[j].to_owned()
        block.write_string(bl)
        block.write_char('\n')
        if bl.contains("}") {
          if bl.contains("for \"test\"") || bl.contains("for \"wbtest\"") {
            is_test_block = true
          }
          j += 1
          break
        }
        j += 1
      }
      if is_test_block {
        buf.write_char('\n')
        buf.write_string(block.to_string())
      }
      i = j
    } else {
      i += 1
    }
  }
  buf.to_string()
}

///|
fn write_if_changed(path : String, contents : String) -> Bool {
  match read_utf8_file(path) {
    Ok(cur) => if cur == contents { return false }
    Err(_) => ()
  }
  match write_utf8_file(path, contents) {
    Ok(_) => true
    Err(e) => die(e)
  }
}

///|
fn usage() -> Unit {
  println(
    "Usage: moon run LinuxTools --target native -- [generate] [Pkg ...] [--with-deps] [--force] [--readmes] [--print-deps]",
  )
}

///|
fn main {
  let args = @env.args()
  let mut with_deps = false
  let mut force = false
  let mut readmes_only = false
  let mut print_deps = false
  let targets : Array[String] = []
  let mut i = 1
  while i < args.length() {
    let a = args[i]
    if a == "generate" {
      ()
    } else if a == "--with-deps" {
      with_deps = true
    } else if a == "--force" {
      force = true
    } else if a == "--readmes" {
      readmes_only = true
    } else if a == "--print-deps" {
      print_deps = true
    } else if a == "--help" || a == "-h" {
      usage()
      return
    } else if !a.has_prefix("-") {
      targets.push(a)
    } else {
      die("unknown flag: \{a}")
    }
    i += 1
  }

  let configs = topo_order(discover_configs())
  if configs.is_empty() {
    println("LinuxTools: no <Pkg>/translation-config.toml found")
    return
  }

  if print_deps {
    for c in configs {
      println("\{c.pkg}: \{comma(c.required_crates)}")
    }
    return
  }

  let t0 = now_us()
  let selected = expand_targets(configs, targets, with_deps)
  let selected_set : Map[String, Bool] = Map([])
  for s in selected {
    selected_set.set(s, true)
  }

  let world = match build_world(configs) {
    Ok(w) => w
    Err(e) => die(e)
  }
  let mod_name = read_module_name()

  // Resolve all packages in topological order so trait_methods has full ancestor info.
  let resolved_map : Map[String, ResolvedPackage] = Map([])
  let trait_methods : Map[String, Array[String]] = Map([])
  let trait_signals : Map[String, Array[(ResolvedSignal, String)]] = Map([])
  for c in configs {
    let res = match resolve_package(world, c) {
      Ok(r) => r
      Err(e) => die("resolve \{c.pkg}: \{e}")
    }
    let tm = collect_trait_methods(res)
    for k, v in tm {
      trait_methods.set(k, v)
    }
    for k, v in collect_trait_signals(res) {
      trait_signals.set(k, v)
    }
    resolved_map.set(c.pkg, res)
  }

  if readmes_only {
    let mut n = 0
    for c in configs {
      write_package_readme(
        c,
        c.pkg,
        readme_key_types(resolved_map.get(c.pkg).unwrap()),
      )
      n += 1
    }
    println("readmes \{n}")
    return
  }

  let gir_paths : Array[String] = []
  for c in configs {
    if !c.gir.is_empty() {
      gir_paths.push(c.gir)
    }
  }

  let mut generated_n = 0
  let mut skipped_stamp = 0
  for c in configs {
    if !selected_set.contains(c.pkg) {
      continue
    }
    let res = resolved_map.get(c.pkg).unwrap()
    let cfg_text = match read_utf8_file("\{c.pkg}/translation-config.toml") {
      Ok(s) => s
      Err(e) => die(e)
    }
    let stamp = compute_stamp(c, cfg_text, gir_paths)
    let gen_dir = "generated/\{c.pkg}"
    let c_path = "\{gen_dir}/\{c.stem}.generated.c"
    let mbt_path = "\{gen_dir}/\{c.stem}.generated.mbt"
    let link_path = "\{gen_dir}/link.json"
    let c_link = "\{c.pkg}/\{c.stem}.generated.c"
    let mbt_link = "\{c.pkg}/\{c.stem}.generated.mbt"
    let pkg_file = "\{c.pkg}/moon.pkg"

    if !force &&
      stamp_matches(c.pkg, stamp) &&
      file_exists(c_path) &&
      file_exists(mbt_path) &&
      file_exists(link_path) {
      ignore(symlink(c_link, "../\{c_path}"))
      ignore(symlink(mbt_link, "../\{mbt_path}"))
      write_package_readme(c, c.pkg, readme_key_types(res))
      skipped_stamp += 1
      continue
    }

    mkdir_p(gen_dir)
    let extra_imports : Map[String, Bool] = Map([])
    let (c_src, mbt_src) = emit_package_sources(
      res,
      trait_methods,
      trait_signals~,
      extra_imports~,
    )
    ignore(write_if_changed(c_path, c_src))
    ignore(write_if_changed(mbt_path, mbt_src))
    ignore(write_if_changed(link_path, emit_link_json(c)))
    match symlink(c_link, "../\{c_path}") {
      Ok(_) => ()
      Err(e) => die(e)
    }
    match symlink(mbt_link, "../\{mbt_path}") {
      Ok(_) => ()
      Err(e) => die(e)
    }
    let extra_tests = match read_utf8_file(pkg_file) {
      Ok(old) => preserve_test_blocks(old)
      Err(_) => ""
    }
    let imports = res.imports.copy()
    for k, _ in extra_imports {
      if k != c.pkg && !imports.contains(k) {
        imports.push(k)
      }
    }
    let moon_pkg_txt = emit_moon_pkg(mod_name, c, imports) + extra_tests
    ignore(write_if_changed(pkg_file, moon_pkg_txt))
    write_package_readme(c, c.pkg, readme_key_types(res))
    write_stamp(c.pkg, stamp)
    generated_n += 1
    println(
      "generated \{c.pkg}: classes=\{res.classes.length()} records=\{res.records.length()} enums=\{res.enums.length()} fns=\{res.functions.length()}",
    )
  }
  println(
    "LinuxTools: generated=\{generated_n} cached=\{skipped_stamp} (\{fmt_ms(now_us() - t0)})",
  )
}
