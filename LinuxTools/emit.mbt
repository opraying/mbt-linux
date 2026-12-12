///|
fn comma(xs : Array[String]) -> String {
  xs.join(", ")
}

///|
/// Emit `.generated.c`, `.generated.mbt`, `link.json`, and `moon.pkg` helpers
/// from a `ResolvedPackage` + cross-package trait index.

///|
fn qual_pkg(cur_pkg : String, target_pkg : String) -> String {
  if cur_pkg == target_pkg {
    ""
  } else {
    "@\{target_pkg}."
  }
}

///|
fn mbt_type_str(cur_pkg : String, ty : MbtTypeKind, for_param : Bool) -> String {
  match ty {
    TUnit => "Unit"
    TBool => "Bool"
    TI8 | TI16 | TI32 => if ty is TI16 { "Int16" } else { "Int" }
    TI64 => "Int64"
    TU8 => "Byte"
    TU16 => "UInt16"
    TU32 => "UInt"
    TU64 => "UInt64"
    TF32 => "Float"
    TF64 => "Double"
    TGType => "@LinuxRuntime.GType"
    TSignalHandlerId => "@LinuxRuntime.SignalHandlerId"
    TString(_) => "String"
    TStrv => if for_param { "ArrayView[String]" } else { "Array[String]" }
    TBytes => "Bytes"
    TArray(inner, _, _) => "ArrayView[\{mbt_type_str(cur_pkg, inner, false)}]"
    TMutByteBuf => "FixedArray[Byte]"
    TRetArray(inner, _, _) => "Array[\{mbt_type_str(cur_pkg, inner, false)}]"
    TGList(_, inner) => "Array[\{mbt_type_str(cur_pkg, inner, false)}]"
    TGObject(p, n) =>
      if for_param {
        "&\{qual_pkg(cur_pkg, p)}Is\{n}"
      } else {
        "\{qual_pkg(cur_pkg, p)}\{n}"
      }
    TBoxed(p, n, _, _, _) | TEnum(p, n) | TBitfield(p, n) =>
      "\{qual_pkg(cur_pkg, p)}\{n}"
  }
}

///|
fn mbt_ffi_type_str(ty : MbtTypeKind, nullable : Bool) -> String {
  match ty {
    TUnit => "Unit"
    TBool => "Bool"
    TI8 | TI16 | TI32 => if ty is TI16 { "Int16" } else { "Int" }
    TI64 => "Int64"
    TU8 => "Byte"
    TU16 => "UInt16"
    TU32 => "UInt"
    TU64 => "UInt64"
    TF32 => "Float"
    TF64 => "Double"
    TGType | TSignalHandlerId => "UInt64"
    TString(_) => "String"
    TStrv => "FixedArray[String]"
    TBytes => "Bytes"
    TMutByteBuf => "FixedArray[Byte]"
    TArray(inner, _, _) =>
      match inner {
        TGObject(_, _) => "FixedArray[@LinuxRuntime.GObjectHandle]"
        TBoxed(_, _, _, _, _) => "FixedArray[@LinuxRuntime.BoxedHandle]"
        TGType => "FixedArray[UInt64]"
        TEnum(_, _) => "FixedArray[Int]"
        TBitfield(_, _) => "FixedArray[UInt]"
        _ => "FixedArray[\{mbt_type_str("", inner, false)}]"
      }
    TRetArray(inner, _, _) =>
      match inner {
        TGType => "FixedArray[UInt64]"
        TString(_) => "FixedArray[String]"
        _ => "FixedArray[\{mbt_type_str("", inner, false)}]"
      }
    TGList(_, inner) =>
      match inner {
        TGObject(_, _) => "FixedArray[@LinuxRuntime.NullableHandle]"
        _ => "FixedArray[String]"
      }
    TGObject(_, _) =>
      if nullable {
        "@LinuxRuntime.NullableHandle"
      } else {
        "@LinuxRuntime.GObjectHandle"
      }
    TBoxed(_, _, _, _, _) =>
      if nullable {
        "@LinuxRuntime.NullableHandle"
      } else {
        "@LinuxRuntime.BoxedHandle"
      }
    TEnum(_, _) => "Int"
    TBitfield(_, _) => "UInt"
  }
}

///|
fn c_abi_type_str(ty : MbtTypeKind, is_return : Bool) -> String {
  match ty {
    TUnit => "void"
    TBool => "int"
    TI8 => "int8_t"
    TI16 => "int16_t"
    TI32 | TEnum(_, _) => "int"
    TI64 => "int64_t"
    TU8 => "uint8_t"
    TU16 => "uint16_t"
    TU32 | TBitfield(_, _) => "unsigned"
    TU64 => "uint64_t"
    TF32 => "float"
    TF64 => "double"
    TGType => "size_t"
    TSignalHandlerId => "uint64_t"
    TString(_) => if is_return { "const char *" } else { "const char *" }
    TBytes | TMutByteBuf => "const void *"
    TStrv
    | TArray(_, _, _)
    | TRetArray(_, _, _)
    | TGList(_, _)
    | TGObject(_, _)
    | TBoxed(_, _, _, _, _) => "void *"
  }
}

///|
fn c_ffi_type_str(ty : MbtTypeKind) -> String {
  match ty {
    TUnit => "void"
    TBool => "int32_t"
    TI8 | TI32 | TEnum(_, _) => "int32_t"
    TI16 => "int16_t"
    TI64 => "int64_t"
    TU8 => "uint8_t"
    TU16 => "uint16_t"
    TU32 | TBitfield(_, _) => "uint32_t"
    TU64 | TGType | TSignalHandlerId => "uint64_t"
    TF32 => "float"
    TF64 => "double"
    TString(_) => "moonbit_string_t"
    TBytes => "moonbit_bytes_t"
    TStrv
    | TArray(_, _, _)
    | TMutByteBuf
    | TRetArray(_, _, _)
    | TGList(_, _)
    | TGObject(_, _)
    | TBoxed(_, _, _, _, _) => "void *"
  }
}

///|
/// A `///|` block marker plus one fixed doc line (generated glue).
fn write_doc1(buf : StringBuilder, line : String) -> Unit {
  buf.write_string("///|\n/// \{line}\n")
}

///|
fn write_doc_comment(
  buf : StringBuilder,
  doc : String,
  docs_url : String,
  indent : String,
) -> Unit {
  buf.write_string("\{indent}///|\n")
  write_doc_lines(buf, doc, docs_url, indent)
}

///|
/// Write the 1–3 line GIR summary plus `/// Docs: <url>` (always the last
/// line) without the `///|` block marker (used inside trait bodies).
fn write_doc_lines(
  buf : StringBuilder,
  doc : String,
  docs_url : String,
  indent : String,
) -> Unit {
  let cleaned = doc
    .replace(old="\r\n", new="\n")
    .replace(old="\r", new="\n")
    .trim()
  let mut wrote_doc = false
  if !cleaned.is_empty() {
    let mut line_cnt = 0
    let mut char_cnt = 0
    for raw_line in cleaned.split("\n") {
      let trimmed = raw_line.trim()
      if trimmed.is_empty() {
        if wrote_doc {
          break
        }
        continue
      }
      if trimmed.has_prefix("#") ||
        trimmed.has_prefix("```") ||
        trimmed.has_prefix("<") {
        if wrote_doc {
          break
        }
        continue
      }
      if line_cnt >= 3 || char_cnt >= 220 {
        break
      }
      let line = trimmed.to_owned()
      let clipped = if line.length() > 140 {
        line[:140].to_owned() + "..."
      } else {
        line
      }
      buf.write_string("\{indent}/// ")
      buf.write_string(clipped)
      buf.write_char('\n')
      wrote_doc = true
      line_cnt += 1
      char_cnt += clipped.length()
    }
  }
  if !docs_url.is_empty() {
    if wrote_doc {
      buf.write_string("\{indent}///\n")
    }
    buf.write_string("\{indent}/// Docs: <\{docs_url}>\n")
  }
}

///|
/// GIR type name for a sanitized MoonBit type name (`GBytes` -> `Bytes`).
fn gir_type_name(name : String) -> String {
  if name.length() > 1 && name.has_prefix("G") {
    let rest = name[1:].to_owned()
    match rest {
      "String"
      | "Bytes"
      | "Array"
      | "Error"
      | "Option"
      | "Result"
      | "Int"
      | "Int16"
      | "Int64"
      | "UInt"
      | "UInt16"
      | "UInt64"
      | "Byte"
      | "Bool"
      | "Float"
      | "Double"
      | "Char"
      | "Unit"
      | "Map"
      | "Ref"
      | "Self"
      | "Iter"
      | "StringBuilder"
      | "FixedArray" => return rest
      _ => ()
    }
  }
  name
}

///|
/// Member-level documentation URL (API_CONSISTENCY.md D11/L11).
/// `kind`: class | iface | struct | enum | flags | ctor | method | type_func |
/// func | signal. `docs_style` (per package): `gi-docgen` (default),
/// `hotdoc` (GStreamer), `gtk-doc` (Graphene), `none`.
fn docs_url_for(
  cfg : TranslationConfig,
  kind : String,
  owner : String,
  owner_ctype : String,
  mem : String,
  c_id : String,
) -> String {
  let b = cfg.docs_base
  if b.is_empty() {
    return ""
  }
  let o = gir_type_name(owner)
  match cfg.docs_style {
    "none" => ""
    "hotdoc" => {
      let page = owner_ctype.to_lower()
      match kind {
        "class" | "iface" | "struct" =>
          if page.is_empty() {
            ""
          } else {
            "\{b}\{page}.html"
          }
        "signal" =>
          if page.is_empty() {
            ""
          } else {
            "\{b}\{page}.html#\{owner_ctype}::\{mem}"
          }
        "ctor" | "method" | "type_func" =>
          if page.is_empty() || c_id.is_empty() {
            ""
          } else {
            "\{b}\{page}.html#\{c_id}"
          }
        _ => ""
      }
    }
    "gtk-doc" => {
      let page = "\{cfg.pkg.to_lower()}-\{o}.html"
      match kind {
        "class" | "iface" | "struct" => "\{b}\{page}"
        "ctor" | "method" | "type_func" =>
          if c_id.is_empty() {
            ""
          } else {
            "\{b}\{page}#\{c_id.replace_all(old="_", new="-")}"
          }
        _ => ""
      }
    }
    _ =>
      match kind {
        "class" | "iface" | "struct" | "enum" | "flags" =>
          "\{b}\{kind}.\{o}.html"
        "func" => "\{b}func.\{mem}.html"
        "enum_func" => "\{b}type_func.\{o}.\{mem}.html"
        _ => "\{b}\{kind}.\{o}.\{mem}.html"
      }
  }
}

///|
fn c_stub_sym(pkg : String, c_id : String) -> String {
  let low = pkg.to_lower()
  if c_id.has_prefix("\{low}_") {
    "mbt_\{c_id}"
  } else {
    "mbt_\{low}_\{c_id}"
  }
}

///|
fn trait_conv_name(pkg : String, name : String) -> String {
  "as_\{pkg.to_lower()}_\{to_snake_case(name)}"
}

///|
fn type_tag_opt(ty : MbtTypeKind, nullable : Bool) -> String {
  let base = type_tag(ty)
  if nullable {
    base + "_opt"
  } else {
    base
  }
}

///|
fn signal_sig_key(sig : ResolvedSignal) -> String {
  let buf = StringBuilder()
  buf.write_string(type_tag(sig.ret_ty))
  for p in sig.params {
    buf.write_char('_')
    buf.write_string(type_tag_opt(p.ty, p.nullable))
  }
  buf.to_string()
}

///|
fn type_tag(ty : MbtTypeKind) -> String {
  match ty {
    TUnit => "void"
    TBool => "bool"
    TI8 => "i8"
    TI16 => "i16"
    TI32 => "i32"
    TI64 => "i64"
    TU8 => "u8"
    TU16 => "u16"
    TU32 => "u32"
    TU64 => "u64"
    TF32 => "f32"
    TF64 => "f64"
    TGType => "gtype"
    TSignalHandlerId => "sighand"
    TString(_) => "str"
    TStrv => "strv"
    TBytes => "bytes"
    TArray(inner, _, _) => "arr_" + type_tag(inner)
    TMutByteBuf => "mutbytes"
    TRetArray(inner, _, _) => "retarr_" + type_tag(inner)
    TGList(is_s, inner) =>
      (if is_s { "slist_" } else { "list_" }) + type_tag(inner)
    TGObject(_, _) => "obj"
    TBoxed(p, n, _, _, _) => "box_\{p.to_lower()}_\{to_snake_case(n)}"
    TEnum(_, _) => "enum"
    TBitfield(_, _) => "bits"
  }
}

///|
/// Collect the method names promoted by each trait (`pkg.Name` -> names),
/// including its `as_<pkg>_<name>` converter, its methods, async methods, and its signals.
pub fn collect_trait_methods(
  resolved : ResolvedPackage,
) -> Map[String, Array[String]] {
  let map : Map[String, Array[String]] = Map([])
  for cl in resolved.classes {
    let names : Array[String] = [trait_conv_name(cl.pkg, cl.name)]
    for m in cl.methods {
      names.push(m.mbt_name)
    }
    for am in cl.async_methods {
      names.push(am.mbt_name)
    }
    for s in cl.signals {
      names.push(s.mbt_name)
    }
    map.set("\{cl.pkg}.\{cl.name}", names)
  }
  map
}

///|
/// Signals declared by each trait (`pkg.Name` -> `(signal, docs url)`), used to
/// emit receiver-typed connectors on subclasses (L7).
pub fn collect_trait_signals(
  resolved : ResolvedPackage,
) -> Map[String, Array[(ResolvedSignal, String)]] {
  let map : Map[String, Array[(ResolvedSignal, String)]] = Map([])
  for cl in resolved.classes {
    let sigs : Array[(ResolvedSignal, String)] = []
    for s in cl.signals {
      sigs.push(
        (
          s,
          docs_url_for(
            resolved.cfg,
            "signal",
            cl.name,
            cl.c_type,
            s.gir_name,
            "",
          ),
        ),
      )
    }
    map.set("\{cl.pkg}.\{cl.name}", sigs)
  }
  map
}

///|
/// Emit `Cls::connect_<signal>` for a signal inherited from `(tpkg, tname)` so
/// the handler receives the receiver's concrete type (L7). Returns false (and
/// emits nothing) when a parameter type lives in a package `cur_pkg` cannot
/// import.
fn emit_typed_sender_connector(
  cfg : TranslationConfig,
  mbt_buf : StringBuilder,
  cls : String,
  tpkg : String,
  tname : String,
  sig : ResolvedSignal,
  url : String,
  extra_imports : Map[String, Bool],
) -> Bool {
  let cur_pkg = cfg.pkg
  let needed : Map[String, Bool] = Map([])
  for p in sig.params {
    record_type_pkgs(needed, p.ty)
  }
  record_type_pkgs(needed, sig.ret_ty)
  for k, _ in needed {
    if k != cur_pkg && !cfg.required_crates.contains(k) {
      return false
    }
  }
  for k, _ in needed {
    if k != cur_pkg {
      extra_imports.set(k, true)
    }
  }
  let cb_ps : Array[String] = [cls]
  let lam_ps : Array[String] = ["s"]
  let lam_args : Array[String] = [
    "\{cls}::from_gobject(@LinuxRuntime.IsGObject::as_gobject(s))",
  ]
  for i in 0..<sig.params.length() {
    let p = sig.params[i]
    let pt = mbt_type_str(cur_pkg, p.ty, false)
    cb_ps.push(if p.nullable { "\{pt}?" } else { pt })
    lam_ps.push("a_\{i}")
    lam_args.push("a_\{i}")
  }
  let cb_ret = signal_ret_mbt_str(cur_pkg, sig.ret_ty)
  write_doc_comment(mbt_buf, sig.doc, url, "")
  let tr = "\{qual_pkg(cur_pkg, tpkg)}Is\{tname}"
  let lam = "fn(\{comma(lam_ps)}) { f(\{comma(lam_args)}) }"
  if sig.detailed {
    mbt_buf.write_string(
      "pub fn \{cls}::\{sig.mbt_name}(self : \{cls}, f : (\{comma(cb_ps)}) -> \{cb_ret}, detail? : String, after? : Bool) -> @LinuxRuntime.SignalHandlerId {\n",
    )
    mbt_buf.write_string(
      "  \{tr}::\{sig.mbt_name}(self, \{lam}, detail?, after?)\n}\n\n",
    )
  } else {
    mbt_buf.write_string(
      "pub fn \{cls}::\{sig.mbt_name}(self : \{cls}, f : (\{comma(cb_ps)}) -> \{cb_ret}, after? : Bool) -> @LinuxRuntime.SignalHandlerId {\n",
    )
    mbt_buf.write_string(
      "  \{tr}::\{sig.mbt_name}(self, \{lam}, after?)\n}\n\n",
    )
  }
  true
}

///|
fn record_type_pkgs(seen : Map[String, Bool], ty : MbtTypeKind) -> Unit {
  match ty {
    TGObject(p, _) | TBoxed(p, _, _, _, _) | TEnum(p, _) | TBitfield(p, _) =>
      seen.set(p, true)
    TGList(_, inner) | TArray(inner, _, _) | TRetArray(inner, _, _) =>
      record_type_pkgs(seen, inner)
    _ => ()
  }
}

///|
fn signal_ret_mbt_str(cur_pkg : String, ty : MbtTypeKind) -> String {
  match ty {
    TUnit => "Unit"
    TBool => "Bool"
    TGObject(_, _) | TBoxed(_, _, _, _, _) =>
      "\{mbt_type_str(cur_pkg, ty, false)}?"
    _ => mbt_type_str(cur_pkg, ty, false)
  }
}

///|
fn signal_ret_ffi_mbt_str(ty : MbtTypeKind) -> String {
  match ty {
    TUnit => "Unit"
    TBool | TI8 | TI32 | TEnum(_, _) => "Int"
    TI16 => "Int16"
    TI64 => "Int64"
    TU8 => "Byte"
    TU16 => "UInt16"
    TU32 | TBitfield(_, _) => "UInt"
    TU64 | TGType => "UInt64"
    TF32 => "Float"
    TF64 => "Double"
    TString(_) => "String"
    TGObject(_, _) => "@LinuxRuntime.GObjectHandle"
    TBoxed(_, _, _, _, _) => "@LinuxRuntime.BoxedHandle"
    _ => "Unit"
  }
}

///|
fn ensure_memcopy_helper(
  pkg : String,
  protos : Map[String, Bool],
  c_proto_buf : StringBuilder,
  sz_str : String,
) -> String {
  let sym = "mbt_\{pkg.to_lower()}_memcopy_\{sz_str}"
  if !protos.contains(sym) {
    protos.set(sym, true)
    c_proto_buf.write_string(
      "static void *\{sym}(void *p) {\n  void *d = linux_boxed_alloc0(\{sz_str});\n  if (p != NULL) { memcpy(d, p, \{sz_str}); }\n  return d;\n}\n\n",
    )
  }
  sym
}

///|
fn boxed_copy_free_c_exprs(
  pkg : String,
  protos : Map[String, Bool],
  c_proto_buf : StringBuilder,
  c_body_buf : StringBuilder,
  gt : String,
  cfn : String,
  ffn : String,
) -> (String, String, String) {
  ignore(c_body_buf)
  let gt_expr = if gt.is_empty() {
    "0"
  } else {
    emit_c_proto(protos, c_proto_buf, gt, "size_t", [])
    "\{gt}()"
  }
  let cfn_expr = if cfn.is_empty() {
    "NULL"
  } else if cfn.has_prefix("__memcopy__:") {
    let sz_str = cfn[12:].to_owned()
    let sym = ensure_memcopy_helper(pkg, protos, c_proto_buf, sz_str)
    "(void *)\{sym}"
  } else {
    emit_c_proto(protos, c_proto_buf, cfn, "void *", ["void *"])
    "(void *)\{cfn}"
  }
  let ffn_expr = if ffn.is_empty() {
    "NULL"
  } else if ffn == "g_free" {
    "(void *)linux_boxed_free_gfree"
  } else {
    emit_c_proto(protos, c_proto_buf, ffn, "void", ["void *"])
    "(void *)\{ffn}"
  }
  (gt_expr, cfn_expr, ffn_expr)
}

///|
fn emit_c_proto(
  protos : Map[String, Bool],
  c_proto_buf : StringBuilder,
  c_id : String,
  ret_c : String,
  arg_cs : Array[String],
) -> Unit {
  if protos.contains(c_id) {
    return
  }
  protos.set(c_id, true)
  if protos.contains("__lazy__:" + c_id) {
    let sig_ps : Array[String] = []
    let call_ps : Array[String] = []
    for i in 0..<arg_cs.length() {
      sig_ps.push("\{arg_cs[i]} a_\{i}")
      call_ps.push("a_\{i}")
    }
    let sig_s = if sig_ps.is_empty() { "void" } else { sig_ps.join(", ") }
    let fn_ptr_args = if arg_cs.is_empty() { "void" } else { arg_cs.join(", ") }
    let fallback = if ret_c == "void" {
      "return;"
    } else if ret_c.contains("*") {
      "return NULL;"
    } else {
      "return 0;"
    }
    let esc_sym = c_id
      .replace(old="\\", new="\\\\")
      .replace(old="\"", new="\\\"")
    c_proto_buf.write_string("static void *mbt_dl_sym_\{c_id} = NULL;\n")
    c_proto_buf.write_string(
      "static __attribute__((unused)) \{ret_c} \{c_id}(\{sig_s}) {\n",
    )
    c_proto_buf.write_string("  if (!mbt_dl_ensure()) { \{fallback} }\n")
    c_proto_buf.write_string(
      "  void *p = __atomic_load_n(&mbt_dl_sym_\{c_id}, __ATOMIC_ACQUIRE);\n",
    )
    c_proto_buf.write_string("  if (p == NULL) {\n")
    c_proto_buf.write_string("    p = dlsym(mbt_dl_handle, \"\{esc_sym}\");\n")
    c_proto_buf.write_string("    if (p == NULL) { \{fallback} }\n")
    c_proto_buf.write_string(
      "    __atomic_store_n(&mbt_dl_sym_\{c_id}, p, __ATOMIC_RELEASE);\n",
    )
    c_proto_buf.write_string("  }\n")
    if ret_c == "void" {
      c_proto_buf.write_string(
        "  ((\{ret_c} (*)(\{fn_ptr_args}))p)(\{call_ps.join(", ")});\n",
      )
    } else {
      c_proto_buf.write_string(
        "  return ((\{ret_c} (*)(\{fn_ptr_args}))p)(\{call_ps.join(", ")});\n",
      )
    }
    c_proto_buf.write_string("}\n")
    return
  }
  c_proto_buf.write_string("\{ret_c} \{c_id}(")
  if arg_cs.is_empty() {
    c_proto_buf.write_string("void")
  } else {
    c_proto_buf.write_string(arg_cs.join(", "))
  }
  c_proto_buf.write_string(");\n")
}

///|
fn strv_transfer_mode(transfer : String) -> String {
  if transfer == "full" {
    "2"
  } else if transfer == "container" {
    "1"
  } else {
    "0"
  }
}

///|
/// Marshal a single MoonBit-ABI parameter into C call slots and optional
/// temporary locals / post-call cleanups.
fn emit_c_param_marshal(
  cur_pkg : String,
  protos : Map[String, Bool],
  c_proto_buf : StringBuilder,
  c_body_buf : StringBuilder,
  p : ResolvedParam,
  arg_idx : Int32,
  proto_slots : Array[String],
  call_slots : Array[String],
  cleanup_strs : Array[String],
) -> Unit {
  proto_slots[p.c_pos] = c_abi_type_str(p.ty, false)
  match p.ty {
    TString(_) => {
      c_body_buf.write_string("  MBT_STR_TMP(c_p\{arg_idx}, arg_\{arg_idx});\n")
      call_slots[p.c_pos] = "c_p\{arg_idx}"
    }
    TStrv => {
      c_body_buf.write_string(
        "  char **c_p\{arg_idx} = linux_strv_from_mbt(arg_\{arg_idx});\n",
      )
      cleanup_strs.push("linux_strv_free_temp(c_p\{arg_idx});")
      call_slots[p.c_pos] = "(void *)c_p\{arg_idx}"
      match p.bytes_len_pos {
        Some(lp) => {
          let l_abi = c_abi_type_str(p.bytes_len_ty, false)
          proto_slots[lp] = l_abi
          c_body_buf.write_string("  size_t c_plen_\{arg_idx} = 0;\n")
          c_body_buf.write_string(
            "  if (c_p\{arg_idx} != NULL) { while (c_p\{arg_idx}[c_plen_\{arg_idx}] != NULL) { c_plen_\{arg_idx}++; } }\n",
          )
          call_slots[lp] = "(\{l_abi})c_plen_\{arg_idx}"
        }
        None => ()
      }
    }
    TBytes => {
      call_slots[p.c_pos] = "linux_bytes_ptr(arg_\{arg_idx})"
      match p.bytes_len_pos {
        Some(lp) => {
          let l_abi = c_abi_type_str(p.bytes_len_ty, false)
          proto_slots[lp] = l_abi
          call_slots[lp] = "(\{l_abi})linux_bytes_len(arg_\{arg_idx})"
        }
        None => ()
      }
    }
    TMutByteBuf => call_slots[p.c_pos] = "linux_fixed_bytes_ptr(arg_\{arg_idx})"
    TArray(inner, fixed_sz_opt, elem_struct_sz) => {
      let fixed_n = fixed_sz_opt.unwrap_or(0)
      match inner {
        TGObject(_, _) => {
          let tf = if p.transfer == "full" { "1" } else { "0" }
          c_body_buf.write_string("  size_t c_alen_\{arg_idx} = 0;\n")
          c_body_buf.write_string(
            "  void **c_arr_\{arg_idx} = linux_pack_gobject_array(arg_\{arg_idx}, \{tf}, &c_alen_\{arg_idx});\n",
          )
          cleanup_strs.push("free(c_arr_\{arg_idx});")
          call_slots[p.c_pos] = "(void *)c_arr_\{arg_idx}"
        }
        TBoxed(_, _, _, _, _) => {
          c_body_buf.write_string("  size_t c_alen_\{arg_idx} = 0;\n")
          c_body_buf.write_string(
            "  void *c_arr_\{arg_idx} = linux_pack_boxed_array(arg_\{arg_idx}, \{elem_struct_sz}, \{fixed_n}, &c_alen_\{arg_idx});\n",
          )
          cleanup_strs.push("free(c_arr_\{arg_idx});")
          call_slots[p.c_pos] = "c_arr_\{arg_idx}"
        }
        TGType =>
          if fixed_n > 0 {
            c_body_buf.write_string(
              "  size_t c_alen_\{arg_idx} = arg_\{arg_idx} != NULL ? (size_t)Moonbit_array_length(arg_\{arg_idx}) : 0;\n",
            )
            c_body_buf.write_string(
              "  size_t c_arr_\{arg_idx}[\{fixed_n}] = {0};\n",
            )
            c_body_buf.write_string(
              "  if (c_alen_\{arg_idx} > 0) { size_t n_ = c_alen_\{arg_idx} < \{fixed_n} ? c_alen_\{arg_idx} : \{fixed_n}; for (size_t k_ = 0; k_ < n_; k_++) { c_arr_\{arg_idx}[k_] = (size_t)((uint64_t *)arg_\{arg_idx})[k_]; } }\n",
            )
            call_slots[p.c_pos] = "(void *)c_arr_\{arg_idx}"
          } else {
            c_body_buf.write_string(
              "  size_t c_alen_\{arg_idx} = arg_\{arg_idx} != NULL ? (size_t)Moonbit_array_length(arg_\{arg_idx}) : 0;\n",
            )
            call_slots[p.c_pos] = "(c_alen_\{arg_idx} > 0 ? (void *)arg_\{arg_idx} : NULL)"
          }
        _ => {
          let el_c = c_abi_type_str(inner, false)
          if fixed_n > 0 {
            c_body_buf.write_string(
              "  size_t c_alen_\{arg_idx} = arg_\{arg_idx} != NULL ? (size_t)Moonbit_array_length(arg_\{arg_idx}) : 0;\n",
            )
            c_body_buf.write_string(
              "  \{el_c} c_arr_\{arg_idx}[\{fixed_n}] = {0};\n",
            )
            c_body_buf.write_string(
              "  if (c_alen_\{arg_idx} > 0) { size_t n_ = c_alen_\{arg_idx} < \{fixed_n} ? c_alen_\{arg_idx} : \{fixed_n}; memcpy(c_arr_\{arg_idx}, arg_\{arg_idx}, n_ * sizeof(\{el_c})); }\n",
            )
            call_slots[p.c_pos] = "(void *)c_arr_\{arg_idx}"
          } else {
            c_body_buf.write_string(
              "  size_t c_alen_\{arg_idx} = arg_\{arg_idx} != NULL ? (size_t)Moonbit_array_length(arg_\{arg_idx}) : 0;\n",
            )
            call_slots[p.c_pos] = "(c_alen_\{arg_idx} > 0 ? (void *)arg_\{arg_idx} : NULL)"
          }
        }
      }
      match p.bytes_len_pos {
        Some(lp) => {
          let l_abi = c_abi_type_str(p.bytes_len_ty, false)
          proto_slots[lp] = l_abi
          if call_slots[lp].is_empty() || call_slots[lp] == "NULL" {
            call_slots[lp] = "(\{l_abi})c_alen_\{arg_idx}"
          } else {
            let prev = call_slots[lp]
            call_slots[lp] = "((\{prev}) < (\{l_abi})c_alen_\{arg_idx} ? (\{prev}) : (\{l_abi})c_alen_\{arg_idx})"
          }
        }
        None => ()
      }
    }
    TGObject(_, _) =>
      if p.transfer == "full" {
        call_slots[p.c_pos] = "linux_ref_if_nonnull(linux_unwrap_gobject(arg_\{arg_idx}))"
      } else {
        call_slots[p.c_pos] = "linux_unwrap_gobject(arg_\{arg_idx})"
      }
    TBoxed(_, _, gt, copy_fn, _) =>
      if p.transfer == "full" && !copy_fn.is_empty() {
        let (_, cfn_expr, _) = boxed_copy_free_c_exprs(
          cur_pkg, protos, c_proto_buf, c_body_buf, gt, copy_fn, "",
        )
        let fn_call = if copy_fn.has_prefix("__memcopy__:") {
          let sz_str = copy_fn[12:].to_owned()
          ensure_memcopy_helper(cur_pkg, protos, c_proto_buf, sz_str)
        } else {
          ignore(cfn_expr)
          copy_fn
        }
        c_body_buf.write_string(
          "  void *box_\{arg_idx} = linux_unwrap_boxed(arg_\{arg_idx});\n",
        )
        call_slots[p.c_pos] = "(box_\{arg_idx} != NULL ? \{fn_call}(box_\{arg_idx}) : NULL)"
      } else {
        call_slots[p.c_pos] = "linux_unwrap_boxed(arg_\{arg_idx})"
      }
    TBool => call_slots[p.c_pos] = "arg_\{arg_idx} ? 1 : 0"
    TGType => call_slots[p.c_pos] = "(size_t)arg_\{arg_idx}"
    TSignalHandlerId => call_slots[p.c_pos] = "arg_\{arg_idx}"
    _ => call_slots[p.c_pos] = "arg_\{arg_idx}"
  }
}

///|
fn emit_c_return_wrap(
  cur_pkg : String,
  protos : Map[String, Bool],
  c_proto_buf : StringBuilder,
  c_body_buf : StringBuilder,
  ty : MbtTypeKind,
  val_expr : String,
  nullable : Bool,
  transfer : String,
  ffi_ret : String,
) -> Unit {
  match ty {
    TUnit => ()
    TBool => c_body_buf.write_string("  return (\{val_expr}) ? 1 : 0;\n")
    TI8
    | TI16
    | TI32
    | TI64
    | TU8
    | TU16
    | TU32
    | TU64
    | TF32
    | TF64
    | TEnum(_, _)
    | TBitfield(_, _) =>
      c_body_buf.write_string("  return (\{ffi_ret})(\{val_expr});\n")
    TGType | TSignalHandlerId =>
      c_body_buf.write_string("  return (uint64_t)(\{val_expr});\n")
    TString(_) => {
      let free_flag = if transfer == "full" { "1" } else { "0" }
      if nullable {
        c_body_buf.write_string(
          "  return linux_utf8_to_string(\{val_expr}, \{free_flag});\n",
        )
      } else {
        c_body_buf.write_string(
          "  return linux_utf8_to_string_nonnull(\{val_expr}, \{free_flag});\n",
        )
      }
    }
    TStrv => {
      let mode = strv_transfer_mode(transfer)
      if nullable {
        c_body_buf.write_string(
          "  return linux_strv_to_mbt((char **)(\{val_expr}), \{mode});\n",
        )
      } else {
        c_body_buf.write_string(
          "  return linux_strv_to_mbt_nonnull((char **)(\{val_expr}), \{mode});\n",
        )
      }
    }
    TBytes | TMutByteBuf | TArray(_, _, _) => ()
    TRetArray(inner, _, _) => {
      let tf = if transfer == "full" || transfer == "container" {
        "1"
      } else {
        "0"
      }
      match inner {
        TF32 =>
          c_body_buf.write_string(
            "  return linux_f32_array_to_mbt((const float *)(\{val_expr}), ret_arr_len, \{tf});\n",
          )
        TGType =>
          c_body_buf.write_string(
            "  return linux_gtype_array_to_mbt((const size_t *)(\{val_expr}), ret_arr_len, \{tf});\n",
          )
        TString(_) => {
          let mode = strv_transfer_mode(transfer)
          c_body_buf.write_string(
            "  return linux_strv_n_to_mbt((const char *const *)(\{val_expr}), ret_arr_len, \{mode});\n",
          )
        }
        _ => c_body_buf.write_string("  return NULL;\n")
      }
    }
    TGList(is_slist, inner) => {
      let is_s = if is_slist { "1" } else { "0" }
      let full_elem = if transfer == "full" { "1" } else { "0" }
      let free_list = if transfer == "none" { "0" } else { "1" }
      match inner {
        TGObject(_, _) =>
          c_body_buf.write_string(
            "  return linux_glist_to_gobject_array(\{val_expr}, \{is_s}, \{full_elem}, \{free_list});\n",
          )
        TString(_) =>
          c_body_buf.write_string(
            "  return linux_glist_to_string_array(\{val_expr}, \{is_s}, \{full_elem}, \{free_list});\n",
          )
        _ => c_body_buf.write_string("  return NULL;\n")
      }
    }
    TGObject(_, _) =>
      if transfer == "full" {
        c_body_buf.write_string(
          "  return linux_wrap_gobject_full(\{val_expr});\n",
        )
      } else {
        c_body_buf.write_string(
          "  return linux_wrap_gobject_none(\{val_expr});\n",
        )
      }
    TBoxed(_, _, gt, cfn, ffn) => {
      let (gt_expr, cfn_expr, ffn_expr) = boxed_copy_free_c_exprs(
        cur_pkg, protos, c_proto_buf, c_body_buf, gt, cfn, ffn,
      )
      let full_flag = if transfer == "full" { "1" } else { "0" }
      c_body_buf.write_string(
        "  return linux_wrap_boxed(\{val_expr}, \{gt_expr}, \{cfn_expr}, \{ffn_expr}, \{full_flag});\n",
      )
    }
  }
}

///|
fn c_stub_ffi_ret(ty : MbtTypeKind) -> String {
  match ty {
    TGObject(_, _)
    | TBoxed(_, _, _, _, _)
    | TStrv
    | TRetArray(_, _, _)
    | TGList(_, _) => "void *"
    _ => c_ffi_type_str(ty)
  }
}

///|
fn is_trailing_opt_param(
  mbt_name : String,
  params : Array[ResolvedParam],
  idx : Int32,
) -> Bool {
  let p = params[idx]
  if p.nullable {
    return true
  }
  match p.ty {
    TBitfield(_, _) =>
      params.length() > 1 &&
      !mbt_name.has_prefix("set_") &&
      !mbt_name.has_suffix("_flags") &&
      !mbt_name.has_suffix("_mask") &&
      !mbt_name.has_suffix("_events")
    _ => false
  }
}

///|
fn callable_first_opt(
  mbt_name : String,
  params : Array[ResolvedParam],
  has_cb : Bool,
) -> Int32 {
  if has_cb {
    return params.length()
  }
  let mut first_opt = params.length()
  while first_opt > 0 && is_trailing_opt_param(mbt_name, params, first_opt - 1) {
    first_opt -= 1
  }
  first_opt
}

///|
/// Parameters that are always labelled optional regardless of position:
/// a nullable `Gio.Cancellable` (auto-created for async calls) and GIO's
/// `io_priority` (defaults to `G_PRIORITY_DEFAULT` = 0).
fn is_always_labelled(p : ResolvedParam) -> Bool {
  match p.ty {
    TGObject("Gio", "Cancellable") => p.nullable
    TI32 => p.name == "io_priority"
    _ => false
  }
}

///|
/// Per-parameter calling convention (API_CONSISTENCY.md D10/L3/L4):
/// `0` positional `T`, `1` positional `T?`, `2` labelled optional `name? : T`.
/// Nullable/flag params are labelled only when they trail at least one
/// positional parameter; a sole or leading nullable parameter stays a
/// positional `T?`.
fn param_styles(
  mbt_name : String,
  params : Array[ResolvedParam],
  has_cb : Bool,
) -> Array[Int32] {
  let styles : Array[Int32] = []
  let rest : Array[ResolvedParam] = []
  let rest_idx : Array[Int32] = []
  for i in 0..<params.length() {
    let p = params[i]
    if is_always_labelled(p) && !mbt_name.has_prefix("set_") {
      styles.push(2)
    } else {
      styles.push(if p.nullable { 1 } else { 0 })
      rest.push(p)
      rest_idx.push(i)
    }
  }
  if !has_cb {
    let mut first_opt = callable_first_opt(mbt_name, rest, false)
    if first_opt == 0 {
      first_opt = 1
    }
    for k in first_opt..<rest.length() {
      styles[rest_idx[k]] = 2
    }
  }
  styles
}

///|
fn callback_mbt_sig(cur_pkg : String, cb : ResolvedCallbackParam) -> String {
  let cb_ps : Array[String] = []
  for p in cb.params {
    let pt = mbt_type_str(cur_pkg, p.ty, false)
    cb_ps.push(if p.nullable { "\{pt}?" } else { pt })
  }
  let cb_ret = match cb.ret_ty {
    TBool => "Bool"
    TI32 => "Int"
    _ => "Unit"
  }
  "(\{comma(cb_ps)}) -> \{cb_ret}"
}

///|
/// L6: `GLib.Bytes` (`GBytes`) params/results are MoonBit `Bytes` in typed APIs.
fn is_gbytes(ty : MbtTypeKind) -> Bool {
  ty is TBoxed("GLib", "GBytes", _, _, _)
}

///|
/// Public type of a callable parameter/result: `GBytes` is shown as `Bytes`
/// when `conv` (every callable except `GLib.GBytes`'s own members).
fn pub_type_str(
  cur_pkg : String,
  ty : MbtTypeKind,
  for_param : Bool,
  conv : Bool,
) -> String {
  if conv && is_gbytes(ty) {
    "Bytes"
  } else {
    mbt_type_str(cur_pkg, ty, for_param)
  }
}

///|
fn callable_ret_mbt_str(
  cur_pkg : String,
  c : ResolvedCallable,
  conv~ : Bool = true,
) -> String {
  if c.out_params.is_empty() {
    let base = pub_type_str(cur_pkg, c.ret_ty, false, conv)
    if c.ret_nullable {
      "\{base}?"
    } else {
      base
    }
  } else if c.raw_ret_ty is TBool || c.raw_ret_ty is TUnit {
    let base = if c.out_params.length() > 1 {
      let parts : Array[String] = []
      for ok in c.out_params {
        match ok {
          OutScalar(op) | OutPtr(op) | OutStruct(op, _, _) =>
            parts.push(pub_type_str(cur_pkg, op.ty, false, true))
        }
      }
      "(\{comma(parts)})"
    } else {
      pub_type_str(cur_pkg, c.ret_ty, false, conv)
    }
    if c.ret_nullable {
      "\{base}?"
    } else {
      base
    }
  } else {
    let parts : Array[String] = []
    let pbase = pub_type_str(cur_pkg, c.raw_ret_ty, false, conv)
    parts.push(if c.ret_nullable { "\{pbase}?" } else { pbase })
    for ok in c.out_params {
      match ok {
        OutScalar(op) | OutPtr(op) | OutStruct(op, _, _) =>
          parts.push(pub_type_str(cur_pkg, op.ty, false, true))
      }
    }
    "(\{comma(parts)})"
  }
}

///|
fn out_scalar_decode_expr(
  cur_pkg : String,
  ty : MbtTypeKind,
  idx : Int32,
) -> String {
  let slot = "out_buf[\{idx}]"
  match ty {
    TBool => "\{slot} != 0UL"
    TI8 => "\{slot}.to_int()"
    TI16 => "Int16::from_int(((\{slot} & 0xFFFFUL).to_int() ^ 0x8000) - 0x8000)"
    TI32 => "\{slot}.to_int()"
    TI64 => "\{slot}.reinterpret_as_int64()"
    TU8 => "\{slot}.to_byte()"
    TU16 => "\{slot}.to_uint16()"
    TU32 => "\{slot}.to_uint()"
    TU64 => slot
    TF32 => "Float::reinterpret_from_uint(\{slot}.to_uint())"
    TF64 => "\{slot}.reinterpret_as_double()"
    TGType => "@LinuxRuntime.GType::from_raw(\{slot})"
    TSignalHandlerId => "@LinuxRuntime.SignalHandlerId::from_raw(\{slot})"
    TEnum(rp, rn) => "\{qual_pkg(cur_pkg, rp)}\{rn}::from_raw(\{slot}.to_int())"
    TBitfield(rp, rn) =>
      "\{qual_pkg(cur_pkg, rp)}\{rn}::from_raw(\{slot}.to_uint())"
    _ => slot
  }
}

///|
fn emit_mbt_return_wrap(
  cur_pkg : String,
  mbt_buf : StringBuilder,
  ty : MbtTypeKind,
  nullable : Bool,
  c_id : String,
  conv~ : Bool = true,
) -> Unit {
  if conv && is_gbytes(ty) {
    if nullable {
      mbt_buf.write_string(
        "  @LinuxRuntime.adopt_boxed(raw).map(@LinuxRuntime.gbytes_to_bytes)\n",
      )
    } else {
      mbt_buf.write_string(
        "  match @LinuxRuntime.adopt_boxed(raw) {\n    Some(h) => @LinuxRuntime.gbytes_to_bytes(h)\n    None => abort(\"unexpected NULL from \{c_id}\")\n  }\n",
      )
    }
    return
  }
  match ty {
    TUnit => ()
    TBool
    | TI8
    | TI16
    | TI32
    | TI64
    | TU8
    | TU16
    | TU32
    | TU64
    | TF32
    | TF64
    | TBytes
    | TMutByteBuf => mbt_buf.write_string("  raw\n")
    TArray(_, _, _) => ()
    TRetArray(inner, _, _) =>
      match inner {
        TGType =>
          mbt_buf.write_string(
            "  Array::from_fixed_array(raw).map(@LinuxRuntime.GType::from_raw)\n",
          )
        _ => mbt_buf.write_string("  Array::from_fixed_array(raw)\n")
      }
    TGType => mbt_buf.write_string("  @LinuxRuntime.GType::from_raw(raw)\n")
    TSignalHandlerId =>
      mbt_buf.write_string("  @LinuxRuntime.SignalHandlerId::from_raw(raw)\n")
    TString(_) =>
      if nullable {
        mbt_buf.write_string("  @LinuxRuntime.string_or_none(raw)\n")
      } else {
        mbt_buf.write_string("  raw\n")
      }
    TStrv =>
      if nullable {
        mbt_buf.write_string("  @LinuxRuntime.strv_or_none(raw)\n")
      } else {
        mbt_buf.write_string("  @LinuxRuntime.strv_to_array(raw)\n")
      }
    TGList(_, inner) =>
      match inner {
        TGObject(rp, rn) =>
          mbt_buf.write_string(
            "  @LinuxRuntime.glist_objects_to_array(raw, \{qual_pkg(cur_pkg, rp)}\{rn}::from_gobject)\n",
          )
        TString(_) =>
          mbt_buf.write_string("  @LinuxRuntime.strv_to_array(raw)\n")
        _ => mbt_buf.write_string("  []\n")
      }
    TGObject(rp, rn) => {
      let ctor = "\{qual_pkg(cur_pkg, rp)}\{rn}::from_gobject"
      if nullable {
        mbt_buf.write_string(
          "  @LinuxRuntime.adopt_gobject(raw).map(\{ctor})\n",
        )
      } else {
        mbt_buf.write_string(
          "  match @LinuxRuntime.adopt_gobject(raw) {\n    Some(h) => \{ctor}(h)\n    None => abort(\"unexpected NULL from \{c_id}\")\n  }\n",
        )
      }
    }
    TBoxed(rp, rn, _, _, _) => {
      let ctor = "\{qual_pkg(cur_pkg, rp)}\{rn}::from_boxed"
      if nullable {
        mbt_buf.write_string("  @LinuxRuntime.adopt_boxed(raw).map(\{ctor})\n")
      } else {
        mbt_buf.write_string(
          "  match @LinuxRuntime.adopt_boxed(raw) {\n    Some(h) => \{ctor}(h)\n    None => abort(\"unexpected NULL from \{c_id}\")\n  }\n",
        )
      }
    }
    TEnum(rp, rn) =>
      mbt_buf.write_string("  \{qual_pkg(cur_pkg, rp)}\{rn}::from_raw(raw)\n")
    TBitfield(rp, rn) =>
      mbt_buf.write_string("  \{qual_pkg(cur_pkg, rp)}\{rn}::from_raw(raw)\n")
  }
}

///|
fn emit_c_tramp_param_conv(
  cur_pkg : String,
  c_proto_buf : StringBuilder,
  c_body_buf : StringBuilder,
  protos : Map[String, Bool],
  p : ResolvedParam,
  idx : Int32,
  tramp_params : Array[String],
  ffi_cb_params : Array[String],
  ffi_cb_args : Array[String],
  conv_lines : Array[String],
) -> Unit {
  tramp_params.push("\{c_abi_type_str(p.ty, false)} p_\{idx}")
  match p.ty {
    TGObject(_, _) => {
      ffi_cb_params.push("void *")
      conv_lines.push("  void *a_\{idx} = linux_wrap_gobject_none(p_\{idx});")
      ffi_cb_args.push("a_\{idx}")
    }
    TBoxed(_, _, gt, cfn, ffn) => {
      ffi_cb_params.push("void *")
      let (gt_expr, cfn_expr, ffn_expr) = boxed_copy_free_c_exprs(
        cur_pkg, protos, c_proto_buf, c_body_buf, gt, cfn, ffn,
      )
      conv_lines.push(
        "  void *a_\{idx} = linux_wrap_boxed(p_\{idx}, \{gt_expr}, \{cfn_expr}, \{ffn_expr}, 0);",
      )
      ffi_cb_args.push("a_\{idx}")
    }
    TString(_) => {
      ffi_cb_params.push("moonbit_string_t")
      if p.nullable {
        conv_lines.push(
          "  moonbit_string_t a_\{idx} = linux_utf8_to_string(p_\{idx}, 0);",
        )
      } else {
        conv_lines.push(
          "  moonbit_string_t a_\{idx} = linux_utf8_to_string_nonnull(p_\{idx}, 0);",
        )
      }
      ffi_cb_args.push("a_\{idx}")
    }
    TStrv => {
      ffi_cb_params.push("void *")
      if p.nullable {
        conv_lines.push(
          "  void *a_\{idx} = linux_strv_to_mbt((char **)p_\{idx}, 0);",
        )
      } else {
        conv_lines.push(
          "  void *a_\{idx} = linux_strv_to_mbt_nonnull((char **)p_\{idx}, 0);",
        )
      }
      ffi_cb_args.push("a_\{idx}")
    }
    TBool => {
      ffi_cb_params.push("int32_t")
      conv_lines.push("  int32_t a_\{idx} = p_\{idx} ? 1 : 0;")
      ffi_cb_args.push("a_\{idx}")
    }
    _ => {
      ffi_cb_params.push(c_ffi_type_str(p.ty))
      ffi_cb_args.push("(\{c_ffi_type_str(p.ty)})p_\{idx}")
    }
  }
}

///|
fn emit_callback_trampoline_c(
  cur_pkg : String,
  c_proto_buf : StringBuilder,
  c_body_buf : StringBuilder,
  protos : Map[String, Bool],
  emitted_cbs : Map[String, String],
  cb : ResolvedCallbackParam,
) -> String {
  let parts : Array[String] = [type_tag(cb.ret_ty)]
  for p in cb.params {
    parts.push(type_tag_opt(p.ty, p.nullable))
  }
  let key = parts.join("_")
  match emitted_cbs.get(key) {
    Some(name) => return name
    None => ()
  }
  let c_tramp = "mbt_\{cur_pkg.to_lower()}_cbtramp_\{key}"
  emitted_cbs.set(key, c_tramp)

  let c_ret = match cb.ret_ty {
    TBool | TI32 => "int"
    _ => "void"
  }
  let ffi_ret = match cb.ret_ty {
    TBool | TI32 => "int32_t"
    _ => "void"
  }
  let tramp_params : Array[String] = []
  let ffi_cb_params : Array[String] = ["void *"]
  let ffi_cb_args : Array[String] = ["closure"]
  let conv_lines : Array[String] = []
  for i in 0..<cb.params.length() {
    emit_c_tramp_param_conv(
      cur_pkg,
      c_proto_buf,
      c_body_buf,
      protos,
      cb.params[i],
      i,
      tramp_params,
      ffi_cb_params,
      ffi_cb_args,
      conv_lines,
    )
  }
  tramp_params.push("void *data")

  c_body_buf.write_string(
    "static \{c_ret} \{c_tramp}(\{comma(tramp_params)}) {\n",
  )
  c_body_buf.write_string("  LINUX_GIL_HOLD_SCOPE;\n")
  c_body_buf.write_string("  void *closure = linux_cb_closure(data);\n")
  if cb.ret_ty is TBool || cb.ret_ty is TI32 {
    c_body_buf.write_string("  if (closure == NULL) { return 0; }\n")
  } else {
    c_body_buf.write_string("  if (closure == NULL) { return; }\n")
  }
  for line in conv_lines {
    c_body_buf.write_string(line)
    c_body_buf.write_char('\n')
  }
  c_body_buf.write_string("  moonbit_incref(closure);\n")
  if cb.ret_ty is TBool || cb.ret_ty is TI32 {
    c_body_buf.write_string(
      "  int r = ((\{ffi_ret} (*)(\{comma(ffi_cb_params)}))linux_cb_invoke(data))(\{comma(ffi_cb_args)});\n",
    )
    c_body_buf.write_string("  moonbit_decref(closure);\n")
    c_body_buf.write_string("  return r;\n")
  } else {
    c_body_buf.write_string(
      "  ((\{ffi_ret} (*)(\{comma(ffi_cb_params)}))linux_cb_invoke(data))(\{comma(ffi_cb_args)});\n",
    )
    c_body_buf.write_string("  moonbit_decref(closure);\n")
  }
  c_body_buf.write_string("}\n\n")
  c_tramp
}

///|
fn emit_callable_full(
  cur_pkg : String,
  c_proto_buf : StringBuilder,
  c_body_buf : StringBuilder,
  protos : Map[String, Bool],
  emitted_c_syms : Map[String, Bool],
  emitted_cbs : Map[String, String],
  mbt_buf : StringBuilder,
  c : ResolvedCallable,
  self_ty : MbtTypeKind?,
  static_owner : String?, // e.g. Some("Button") for Button::new
  trait_owner : (String, String)?, // Some((pkg, "Button")) for IsButton default impl
  docs_url : String,
) -> Unit {
  let c_sym = c_stub_sym(cur_pkg, c.c_identifier)
  let static_owner_s = static_owner.unwrap_or("")
  let extern_name = "c_\{c.c_identifier}_\{c.kind}_\{static_owner_s}"
  let mut scalar_count = 0
  let mut ptr_count = 0
  for ok in c.out_params {
    match ok {
      OutScalar(_) => scalar_count += 1
      OutPtr(_) | OutStruct(_, _, _) => ptr_count += 1
    }
  }
  let bool_ret_out = c.raw_ret_ty is TBool
  let has_primary_ret = !c.out_params.is_empty() &&
    !(c.raw_ret_ty is TUnit) &&
    !bool_ret_out
  let single_ptr_fast = c.out_params.length() == 1 &&
    ptr_count == 1 &&
    !has_primary_ret
  let scalar_fast = scalar_count > 0 && ptr_count == 0 && !has_primary_ret
  let general_out = !c.out_params.is_empty() && !single_ptr_fast && !scalar_fast
  let has_scalar_out = scalar_fast || (general_out && scalar_count > 0)
  let has_ptr_out = general_out && ptr_count > 0
  let ret_arr_len_pos : Int32? = match c.ret_ty {
    TRetArray(_, lp, _) => Some(lp)
    _ => None
  }

  let cb_tramp_c = match c.cb_param {
    Some(cb) =>
      emit_callback_trampoline_c(
        cur_pkg, c_proto_buf, c_body_buf, protos, emitted_cbs, cb,
      )
    None => ""
  }

  let general_box_helpers : Map[Int32, String] = Map([])
  if has_ptr_out {
    for k in 0..<c.out_params.length() {
      let op_opt : ResolvedParam? = match c.out_params[k] {
        OutPtr(op) | OutStruct(op, _, _) => Some(op)
        OutScalar(_) => None
      }
      match op_opt {
        Some(op) =>
          match op.ty {
            TBoxed(rp, rn, gt, cfn, ffn) => {
              let hsym = "mbt_\{cur_pkg.to_lower()}_wrap_box_\{rp.to_lower()}_\{to_snake_case(rn)}"
              if !protos.contains("wrap_box:" + hsym) {
                protos.set("wrap_box:" + hsym, true)
                let (gt_e, cf_e, ff_e) = boxed_copy_free_c_exprs(
                  cur_pkg, protos, c_proto_buf, c_body_buf, gt, cfn, ffn,
                )
                c_body_buf.write_string(
                  "MOONBIT_FFI_EXPORT void *\{hsym}(uint64_t addr, int32_t transfer_full) {\n  return linux_wrap_boxed_addr(addr, \{gt_e}, \{cf_e}, \{ff_e}, transfer_full);\n}\n\n",
                )
              }
              let mbt_wrap_fn = "c_wrap_box_\{rp}_\{rn}_\{c.c_identifier}_\{c.kind}_\{static_owner_s}_\{k}"
              mbt_buf.write_string("///|\n")
              mbt_buf.write_string(
                "extern \"C\" fn \{mbt_wrap_fn}(addr : UInt64, full : Int) -> @LinuxRuntime.NullableHandle = \"\{hsym}\"\n\n",
              )
              general_box_helpers.set(k, mbt_wrap_fn)
            }
            _ => ()
          }
        None => ()
      }
    }
  }

  if !emitted_c_syms.contains(c_sym) {
    emitted_c_syms.set(c_sym, true)
    let proto_slots : Array[String] = []
    let call_slots : Array[String] = []
    for _ in 0..<c.c_arity {
      proto_slots.push("void *")
      call_slots.push("NULL")
    }
    let abi_ret = if !c.out_params.is_empty() {
      c_abi_type_str(c.raw_ret_ty, true)
    } else {
      c_abi_type_str(c.ret_ty, true)
    }

    let ffi_ret = if has_primary_ret {
      c_stub_ffi_ret(c.raw_ret_ty)
    } else if scalar_fast || general_out {
      if bool_ret_out {
        "int32_t"
      } else {
        "void"
      }
    } else if single_ptr_fast {
      match c.out_params[0] {
        OutPtr(op) | OutStruct(op, _, _) => c_stub_ffi_ret(op.ty)
        OutScalar(_) => "int32_t"
      }
    } else {
      c_stub_ffi_ret(c.ret_ty)
    }

    let ffi_args : Array[String] = []
    match self_ty {
      Some(st) => ffi_args.push("\{c_ffi_type_str(st)} self_h")
      None => ()
    }
    for i in 0..<c.params.length() {
      let p = c.params[i]
      ffi_args.push("\{c_ffi_type_str(p.ty)} arg_\{i}")
    }
    match c.cb_param {
      Some(cb) => {
        ffi_args.push("int32_t cb_has")
        ffi_args.push("void *cb_invoke")
        ffi_args.push("void *cb_closure")
        ignore(cb)
      }
      None => ()
    }
    if has_scalar_out {
      ffi_args.push("uint64_t *out_buf")
    }
    if has_ptr_out {
      ffi_args.push("uint64_t *out_ptrs")
    }
    c_body_buf.write_string("MOONBIT_FFI_EXPORT \{ffi_ret} \{c_sym}(")
    if ffi_args.is_empty() {
      c_body_buf.write_string("void")
    } else {
      c_body_buf.write_string(ffi_args.join(", "))
    }
    c_body_buf.write_string(") {\n")

    let cleanup_strs : Array[String] = []
    for i in 0..<c.params.length() {
      emit_c_param_marshal(
        cur_pkg,
        protos,
        c_proto_buf,
        c_body_buf,
        c.params[i],
        i,
        proto_slots,
        call_slots,
        cleanup_strs,
      )
    }

    match ret_arr_len_pos {
      Some(lp) => {
        proto_slots[lp] = "void *"
        c_body_buf.write_string("  size_t ret_arr_len = 0;\n")
        call_slots[lp] = "&ret_arr_len"
      }
      None => ()
    }

    match c.cb_param {
      Some(cb) => {
        if cb.scope == "notified" {
          c_body_buf.write_string(
            "  linux_cb *cb_ctx = cb_has ? linux_cb_new(cb_invoke, cb_closure) : NULL;\n",
          )
          call_slots[cb.userdata_c_pos] = "(void *)cb_ctx"
          match cb.destroy_c_pos {
            Some(dp) => {
              proto_slots[dp] = "void *"
              call_slots[dp] = "cb_has ? (void *)linux_cb_destroy_notify : NULL"
            }
            None => ()
          }
        } else {
          c_body_buf.write_string(
            "  linux_cb cb_ctx = { cb_invoke, cb_closure };\n",
          )
          c_body_buf.write_string("  int32_t cb_need_decref = 0;\n")
          c_body_buf.write_string(
            "  if (cb_has) {\n    moonbit_incref(cb_closure);\n    cb_need_decref = 1;\n  }\n",
          )
          cleanup_strs.push(
            "if (cb_need_decref) { moonbit_decref(cb_closure); }",
          )
          call_slots[cb.userdata_c_pos] = "cb_has ? (void *)&cb_ctx : NULL"
        }
        proto_slots[cb.cb_c_pos] = "void *"
        proto_slots[cb.userdata_c_pos] = "void *"
        call_slots[cb.cb_c_pos] = "cb_has ? (void *)\{cb_tramp_c} : NULL"
      }
      None => ()
    }

    for k in 0..<c.out_params.length() {
      match c.out_params[k] {
        OutScalar(op) => {
          proto_slots[op.c_pos] = "void *"
          c_body_buf.write_string(
            "  \{c_abi_type_str(op.ty, false)} out_\{k} = 0;\n",
          )
          call_slots[op.c_pos] = "&out_\{k}"
        }
        OutPtr(op) => {
          proto_slots[op.c_pos] = "void *"
          let out_c_ty = match op.ty {
            TString(_) => "char *"
            TStrv => "char **"
            _ => "void *"
          }
          c_body_buf.write_string("  \{out_c_ty} out_val_\{k} = NULL;\n")
          call_slots[op.c_pos] = "&out_val_\{k}"
        }
        OutStruct(op, _, sz) => {
          proto_slots[op.c_pos] = "void *"
          let buf_sz = if sz < 16 { 16 } else { sz }
          c_body_buf.write_string(
            "  _Alignas(16) unsigned char out_val_\{k}[\{buf_sz}];\n  memset(out_val_\{k}, 0, sizeof(out_val_\{k}));\n",
          )
          call_slots[op.c_pos] = "out_val_\{k}"
        }
      }
    }

    let proto_args : Array[String] = []
    let call_args : Array[String] = []
    match self_ty {
      Some(st) => {
        proto_args.push(c_abi_type_str(st, false))
        match st {
          TGObject(_, _) =>
            if c.self_transfer_full {
              call_args.push(
                "linux_ref_if_nonnull(linux_unwrap_gobject(self_h))",
              )
            } else {
              call_args.push("linux_unwrap_gobject(self_h)")
            }
          TBoxed(_, _, gt, cfn, _) =>
            if c.self_transfer_full {
              let (_, cfn_e, _) = boxed_copy_free_c_exprs(
                cur_pkg, protos, c_proto_buf, c_body_buf, gt, cfn, "",
              )
              let fn_call = if c.self_copy_fn.has_prefix("__memcopy__:") {
                ensure_memcopy_helper(
                  cur_pkg,
                  protos,
                  c_proto_buf,
                  c.self_copy_fn[12:].to_owned(),
                )
              } else {
                ignore(cfn_e)
                c.self_copy_fn
              }
              call_args.push("\{fn_call}(linux_unwrap_boxed(self_h))")
            } else {
              call_args.push("linux_unwrap_boxed(self_h)")
            }
          _ => call_args.push("self_h")
        }
      }
      None => ()
    }
    for slot in proto_slots {
      proto_args.push(slot)
    }
    for slot in call_slots {
      call_args.push(slot)
    }
    if c.throws {
      proto_args.push("void **")
      c_body_buf.write_string("  void *gerr = NULL;\n")
      call_args.push("&gerr")
    }
    emit_c_proto(protos, c_proto_buf, c.c_identifier, abi_ret, proto_args)

    let has_c_ret = !(abi_ret == "void")
    if has_c_ret {
      c_body_buf.write_string("  \{abi_ret} ret;\n")
    }
    if c.nogil {
      c_body_buf.write_string("  ")
    } else {
      c_body_buf.write_string("  {\n    LINUX_GIL_RELEASE_SCOPE;\n    ")
    }
    if has_c_ret {
      c_body_buf.write_string("ret = ")
    }
    c_body_buf.write_string("\{c.c_identifier}(\{comma(call_args)});\n")
    if !c.nogil {
      c_body_buf.write_string("  }\n")
    }
    for s in cleanup_strs {
      c_body_buf.write_string("  \{s}\n")
    }
    if c.throws {
      c_body_buf.write_string("  linux_stash_gerror(gerr);\n")
    }

    if has_scalar_out {
      c_body_buf.write_string("  if (out_buf != NULL) {\n")
      let mut si = 0
      for k in 0..<c.out_params.length() {
        match c.out_params[k] {
          OutScalar(op) => {
            c_body_buf.write_string("    uint64_t u_\{si} = 0;\n")
            match op.ty {
              TI8 | TI16 | TI32 | TEnum(_, _) =>
                c_body_buf.write_string(
                  "    int64_t sv_\{si} = (int64_t)out_\{k};\n    memcpy(&u_\{si}, &sv_\{si}, sizeof(u_\{si}));\n",
                )
              TBool =>
                c_body_buf.write_string(
                  "    u_\{si} = out_\{k} ? 1ULL : 0ULL;\n",
                )
              _ =>
                c_body_buf.write_string(
                  "    memcpy(&u_\{si}, &out_\{k}, sizeof(out_\{k}) < sizeof(u_\{si}) ? sizeof(out_\{k}) : sizeof(u_\{si}));\n",
                )
            }
            c_body_buf.write_string("    out_buf[\{si}] = u_\{si};\n")
            si += 1
          }
          _ => ()
        }
      }
      c_body_buf.write_string("  }\n")
    }

    if has_ptr_out {
      c_body_buf.write_string("  if (out_ptrs != NULL) {\n")
      if bool_ret_out {
        c_body_buf.write_string("    if (ret) {\n")
      }
      let mut pi = 0
      for k in 0..<c.out_params.length() {
        match c.out_params[k] {
          OutPtr(_) => {
            c_body_buf.write_string(
              "      out_ptrs[\{pi}] = (uint64_t)(uintptr_t)out_val_\{k};\n",
            )
            pi += 1
          }
          OutStruct(op, flat_gt, sz) => {
            let copy_call = if !flat_gt.is_empty() {
              emit_c_proto(protos, c_proto_buf, flat_gt, "size_t", [])
              emit_c_proto(protos, c_proto_buf, "g_boxed_copy", "void *", [
                "size_t", "const void *",
              ])
              "g_boxed_copy(\{flat_gt}(), out_val_\{k})"
            } else {
              let cfn_s = match op.ty {
                TBoxed(_, _, _, cf, _) => cf
                _ => ""
              }
              if cfn_s.has_prefix("__memcopy__:") {
                let sym = ensure_memcopy_helper(
                  cur_pkg,
                  protos,
                  c_proto_buf,
                  cfn_s[12:].to_owned(),
                )
                "\{sym}(out_val_\{k})"
              } else {
                let sym = ensure_memcopy_helper(
                  cur_pkg,
                  protos,
                  c_proto_buf,
                  sz.to_string(),
                )
                "\{sym}(out_val_\{k})"
              }
            }
            c_body_buf.write_string("      void *out_cp_\{k} = \{copy_call};\n")
            c_body_buf.write_string(
              "      out_ptrs[\{pi}] = (uint64_t)(uintptr_t)out_cp_\{k};\n",
            )
            pi += 1
          }
          OutScalar(_) => ()
        }
      }
      if bool_ret_out {
        c_body_buf.write_string("    }\n")
      }
      c_body_buf.write_string("  }\n")
    }

    if has_primary_ret {
      emit_c_return_wrap(
        cur_pkg,
        protos,
        c_proto_buf,
        c_body_buf,
        c.raw_ret_ty,
        "ret",
        c.ret_nullable,
        c.ret_transfer,
        ffi_ret,
      )
    } else if scalar_fast || general_out {
      if bool_ret_out {
        c_body_buf.write_string("  return ret ? 1 : 0;\n")
      }
    } else if single_ptr_fast {
      match c.out_params[0] {
        OutPtr(op) => {
          if bool_ret_out {
            c_body_buf.write_string("  if (!ret) {\n")
            match op.ty {
              TString(_) =>
                c_body_buf.write_string("    return linux_null_string();\n")
              TStrv =>
                c_body_buf.write_string("    return linux_null_strv();\n")
              _ => c_body_buf.write_string("    return NULL;\n")
            }
            c_body_buf.write_string("  }\n")
          }
          emit_c_return_wrap(
            cur_pkg,
            protos,
            c_proto_buf,
            c_body_buf,
            op.ty,
            "out_val_0",
            bool_ret_out,
            op.transfer,
            ffi_ret,
          )
        }
        OutStruct(op, flat_gt, sz) => {
          if bool_ret_out {
            c_body_buf.write_string("  if (!ret) { return NULL; }\n")
          }
          let copy_call = if !flat_gt.is_empty() {
            emit_c_proto(protos, c_proto_buf, flat_gt, "size_t", [])
            emit_c_proto(protos, c_proto_buf, "g_boxed_copy", "void *", [
              "size_t", "const void *",
            ])
            "g_boxed_copy(\{flat_gt}(), out_val_0)"
          } else {
            let sym = ensure_memcopy_helper(
              cur_pkg,
              protos,
              c_proto_buf,
              sz.to_string(),
            )
            "\{sym}(out_val_0)"
          }
          c_body_buf.write_string("  void *out_copy = \{copy_call};\n")
          emit_c_return_wrap(
            cur_pkg,
            protos,
            c_proto_buf,
            c_body_buf,
            op.ty,
            "out_copy",
            bool_ret_out,
            "full",
            ffi_ret,
          )
        }
        OutScalar(_) => ()
      }
    } else {
      emit_c_return_wrap(
        cur_pkg,
        protos,
        c_proto_buf,
        c_body_buf,
        c.ret_ty,
        "ret",
        c.ret_nullable,
        c.ret_transfer,
        ffi_ret,
      )
    }
    c_body_buf.write_string("}\n\n")
  }

  // MoonBit extern "C"
  let borrow_names : Array[String] = []
  let ext_params : Array[String] = []
  match self_ty {
    Some(st) => {
      borrow_names.push("self_h")
      ext_params.push("self_h : \{mbt_ffi_type_str(st, false)}")
    }
    None => ()
  }
  for i in 0..<c.params.length() {
    let p = c.params[i]
    let an = "p_\{i}"
    match p.ty {
      TString(_)
      | TStrv
      | TBytes
      | TMutByteBuf
      | TArray(_, _, _)
      | TGObject(_, _)
      | TBoxed(_, _, _, _, _) => borrow_names.push(an)
      _ => ()
    }
    ext_params.push("\{an} : \{mbt_ffi_type_str(p.ty, false)}")
  }
  match c.cb_param {
    Some(cb) => {
      let cb_args_pub : Array[String] = []
      let cb_args_ffi : Array[String] = []
      for p in cb.params {
        cb_args_ffi.push(mbt_ffi_type_str(p.ty, true))
        match p.ty {
          TGObject(_, _) =>
            cb_args_pub.push(
              if p.nullable {
                "@LinuxRuntime.GObjectHandle?"
              } else {
                "@LinuxRuntime.GObjectHandle"
              },
            )
          TBoxed(_, _, _, _, _) =>
            cb_args_pub.push(
              if p.nullable {
                "@LinuxRuntime.BoxedHandle?"
              } else {
                "@LinuxRuntime.BoxedHandle"
              },
            )
          TString(_) =>
            cb_args_pub.push(if p.nullable { "String?" } else { "String" })
          TStrv =>
            cb_args_pub.push(
              if p.nullable {
                "Array[String]?"
              } else {
                "Array[String]"
              },
            )
          TEnum(_, _) => cb_args_pub.push("Int")
          TBitfield(_, _) => cb_args_pub.push("UInt")
          _ => cb_args_pub.push(mbt_type_str(cur_pkg, p.ty, false))
        }
      }
      let cb_ret_pub = match cb.ret_ty {
        TBool => "Bool"
        TI32 => "Int"
        _ => "Unit"
      }
      let cb_ret_ffi = match cb.ret_ty {
        TBool | TI32 => "Int"
        _ => "Unit"
      }
      let inner_fn_ty = "(\{comma(cb_args_pub)}) -> \{cb_ret_pub}"
      let invoke_params : Array[String] = [inner_fn_ty]
      for af in cb_args_ffi {
        invoke_params.push(af)
      }
      ext_params.push("cb_has : Bool")
      ext_params.push(
        "cb_invoke : FuncRef[(\{comma(invoke_params)}) -> \{cb_ret_ffi}]",
      )
      ext_params.push("cb_closure : \{inner_fn_ty}")
      borrow_names.push("cb_closure")
    }
    None => ()
  }
  if has_scalar_out {
    borrow_names.push("out_buf")
    ext_params.push("out_buf : FixedArray[UInt64]")
  }
  if has_ptr_out {
    borrow_names.push("out_ptrs")
    ext_params.push("out_ptrs : FixedArray[UInt64]")
  }
  mbt_buf.write_string("///|\n")
  if !borrow_names.is_empty() {
    mbt_buf.write_string("#borrow(\{comma(borrow_names)})\n")
  }
  let ext_ret = if has_primary_ret {
    mbt_ffi_type_str(c.raw_ret_ty, true)
  } else if scalar_fast || general_out {
    if bool_ret_out {
      "Bool"
    } else {
      "Unit"
    }
  } else {
    mbt_ffi_type_str(c.ret_ty, true)
  }
  mbt_buf.write_string(
    "extern \"C\" fn \{extern_name}(\{comma(ext_params)}) -> \{ext_ret} = \"\{c_sym}\"\n\n",
  )

  let styles = param_styles(c.mbt_name, c.params, c.cb_param is Some(_))
  let conv = !(cur_pkg == "GLib" && static_owner == Some("GBytes"))
  let sig_params : Array[String] = []
  match trait_owner {
    Some(_) => sig_params.push("self")
    None =>
      match self_ty {
        Some(st) =>
          sig_params.push("self : \{mbt_type_str(cur_pkg, st, false)}")
        None => ()
      }
  }
  for i in 0..<c.params.length() {
    let p = c.params[i]
    let ty_s = pub_type_str(cur_pkg, p.ty, true, conv)
    if styles[i] == 2 {
      match (trait_owner, p.nullable, p.ty) {
        (None, false, TBitfield(bp, bn)) =>
          sig_params.push(
            "\{p.name}? : \{ty_s} = \{qual_pkg(cur_pkg, bp)}\{bn}::empty()",
          )
        (None, false, TI32) => sig_params.push("\{p.name}? : \{ty_s} = 0")
        _ => sig_params.push("\{p.name}? : \{ty_s}")
      }
    } else if p.nullable {
      sig_params.push("\{p.name} : \{ty_s}?")
    } else {
      sig_params.push("\{p.name} : \{ty_s}")
    }
  }
  match c.cb_param {
    Some(cb) => {
      let cb_ty = callback_mbt_sig(cur_pkg, cb)
      // A sole nullable callback stays a positional Option (D10/L3).
      let cb_positional = cb.nullable && c.params.is_empty()
      match trait_owner {
        Some(_) =>
          sig_params.push(
            if cb.nullable && !cb_positional {
              "\{cb.mbt_name}?"
            } else {
              cb.mbt_name
            },
          )
        None =>
          sig_params.push(
            if cb_positional {
              "\{cb.mbt_name} : (\{cb_ty})?"
            } else if cb.nullable {
              "\{cb.mbt_name}? : \{cb_ty}"
            } else {
              "\{cb.mbt_name} : \{cb_ty}"
            },
          )
      }
    }
    None => ()
  }

  let ret_mbt_full = callable_ret_mbt_str(cur_pkg, c, conv~)
  let raise_suffix = if c.throws { " raise @LinuxRuntime.GError" } else { "" }

  match trait_owner {
    Some((opkg, oname)) => {
      mbt_buf.write_string("///|\n")
      mbt_buf.write_string(
        "impl \{qual_pkg(cur_pkg, opkg)}Is\{oname} with \{c.mbt_name}(\{comma(sig_params)}) {\n",
      )
    }
    None => {
      write_doc_comment(mbt_buf, c.doc, docs_url, "")
      let qual_fn = match static_owner {
        Some(owner) => "\{owner}::\{c.mbt_name}"
        None => c.mbt_name
      }
      mbt_buf.write_string(
        "pub fn \{qual_fn}(\{comma(sig_params)}) -> \{ret_mbt_full}\{raise_suffix} {\n",
      )
    }
  }

  let call_args : Array[String] = []
  let keep_lines : Array[String] = []
  match self_ty {
    Some(TGObject(_, _)) => {
      let expr = match trait_owner {
        Some((opkg, oname)) => "self.\{trait_conv_name(opkg, oname)}().0"
        None => "self.0"
      }
      mbt_buf.write_string("  let self_h = \{expr}\n")
      call_args.push("self_h")
      keep_lines.push("  @LinuxRuntime.keep_alive_gobject(self_h)")
    }
    Some(TBoxed(_, _, _, _, _)) => {
      mbt_buf.write_string("  let self_h = self.0\n")
      call_args.push("self_h")
      keep_lines.push("  @LinuxRuntime.keep_alive_boxed(self_h)")
    }
    _ => ()
  }

  for i in 0..<c.params.length() {
    let p = c.params[i]
    let vname = "arg_\{i}"
    match p.ty {
      TString(_) => {
        if p.nullable {
          mbt_buf.write_string(
            "  let \{vname} = @LinuxRuntime.string_or_null(\{p.name})\n",
          )
        } else {
          mbt_buf.write_string("  let \{vname} = \{p.name}\n")
        }
        call_args.push(vname)
        keep_lines.push("  @LinuxRuntime.keep_alive_string(\{vname})")
      }
      TStrv => {
        if p.nullable {
          mbt_buf.write_string(
            "  let \{vname} = @LinuxRuntime.strv_or_null(\{p.name})\n",
          )
        } else {
          mbt_buf.write_string(
            "  let \{vname} = @LinuxRuntime.strv_from_array(\{p.name})\n",
          )
        }
        call_args.push(vname)
        keep_lines.push("  @LinuxRuntime.keep_alive_strv(\{vname})")
      }
      TBytes => {
        if p.nullable {
          mbt_buf.write_string(
            "  let \{vname} = @LinuxRuntime.bytes_or_null(\{p.name})\n",
          )
        } else {
          mbt_buf.write_string("  let \{vname} = \{p.name}\n")
        }
        call_args.push(vname)
        keep_lines.push("  @LinuxRuntime.keep_alive_bytes(\{vname})")
      }
      TMutByteBuf => {
        mbt_buf.write_string("  let \{vname} = \{p.name}\n")
        call_args.push(vname)
        keep_lines.push("  @LinuxRuntime.keep_alive_fixed_bytes(\{vname})")
      }
      TArray(inner, _, _) => {
        let make_fixed = fn(src : String) -> String {
          match inner {
            TGObject(_, _) =>
              "FixedArray::makei((\{src}).length(), fn(idx_) { @LinuxRuntime.IsGObject::as_gobject((\{src})[idx_]) })"
            TBoxed(_, _, _, _, _) =>
              "FixedArray::makei((\{src}).length(), fn(idx_) { (\{src})[idx_].as_boxed() })"
            TGType =>
              "FixedArray::makei((\{src}).length(), fn(idx_) { (\{src})[idx_].raw() })"
            TEnum(_, _) =>
              "FixedArray::makei((\{src}).length(), fn(idx_) { (\{src})[idx_].to_raw() })"
            TBitfield(_, _) =>
              "FixedArray::makei((\{src}).length(), fn(idx_) { (\{src})[idx_].raw })"
            _ =>
              "FixedArray::makei((\{src}).length(), fn(idx_) { (\{src})[idx_] })"
          }
        }
        if p.nullable {
          let expr = make_fixed("xs")
          mbt_buf.write_string(
            "  let \{vname} = match \{p.name} {\n    Some(xs) => \{expr}\n    None => []\n  }\n",
          )
        } else {
          let expr = make_fixed(p.name)
          mbt_buf.write_string("  let \{vname} = \{expr}\n")
        }
        match inner {
          TGObject(_, _) =>
            keep_lines.push(
              "  for x_ in \{vname} { @LinuxRuntime.keep_alive_gobject(x_) }",
            )
          TBoxed(_, _, _, _, _) =>
            keep_lines.push(
              "  for x_ in \{vname} { @LinuxRuntime.keep_alive_boxed(x_) }",
            )
          _ => ()
        }
        call_args.push(vname)
      }
      TGObject(_, _) => {
        if p.nullable {
          mbt_buf.write_string(
            "  let \{vname} = @LinuxRuntime.gobject_or_none(\{p.name}.map(fn(x) { @LinuxRuntime.IsGObject::as_gobject(x) }))\n",
          )
        } else {
          mbt_buf.write_string(
            "  let \{vname} = @LinuxRuntime.IsGObject::as_gobject(\{p.name})\n",
          )
        }
        call_args.push(vname)
        keep_lines.push("  @LinuxRuntime.keep_alive_gobject(\{vname})")
      }
      TBoxed(_, _, _, _, _) => {
        if conv && is_gbytes(p.ty) {
          if p.nullable {
            mbt_buf.write_string(
              "  let \{vname} = @LinuxRuntime.boxed_or_none(\{p.name}.map(@LinuxRuntime.gbytes_from_bytes))\n",
            )
          } else {
            mbt_buf.write_string(
              "  let \{vname} = @LinuxRuntime.gbytes_from_bytes(\{p.name})\n",
            )
          }
        } else if p.nullable {
          mbt_buf.write_string(
            "  let \{vname} = @LinuxRuntime.boxed_or_none(\{p.name}.map(fn(x) { x.as_boxed() }))\n",
          )
        } else {
          mbt_buf.write_string("  let \{vname} = \{p.name}.as_boxed()\n")
        }
        call_args.push(vname)
        keep_lines.push("  @LinuxRuntime.keep_alive_boxed(\{vname})")
      }
      TGType | TSignalHandlerId => call_args.push("\{p.name}.raw()")
      TEnum(_, _) => call_args.push("\{p.name}.to_raw()")
      TBitfield(_, _) =>
        if styles[i] == 2 && !p.nullable && trait_owner is Some(_) {
          call_args.push("match \{p.name} { Some(f) => f.raw; None => 0U }")
        } else {
          call_args.push("\{p.name}.raw")
        }
      TI32 if styles[i] == 2 && trait_owner is Some(_) =>
        call_args.push("\{p.name}.unwrap_or(0)")
      _ => call_args.push(p.name)
    }
  }

  match c.cb_param {
    Some(cb) => {
      let cb_args_pub : Array[String] = []
      let invoke_params : Array[String] = ["g"]
      let invoke_call_args : Array[String] = []
      let wrap_params : Array[String] = []
      let wrap_call_args : Array[String] = []
      for i in 0..<cb.params.length() {
        let p = cb.params[i]
        let an = "x_\{i}"
        invoke_params.push(an)
        wrap_params.push("w_\{i}")
        match p.ty {
          TGObject(rp, rn) =>
            if p.nullable {
              cb_args_pub.push("@LinuxRuntime.GObjectHandle?")
              invoke_call_args.push("@LinuxRuntime.adopt_gobject(\{an})")
              wrap_call_args.push(
                "w_\{i}.map(\{qual_pkg(cur_pkg, rp)}\{rn}::from_gobject)",
              )
            } else {
              cb_args_pub.push("@LinuxRuntime.GObjectHandle")
              invoke_call_args.push(
                "@LinuxRuntime.adopt_gobject(\{an}).unwrap()",
              )
              wrap_call_args.push(
                "\{qual_pkg(cur_pkg, rp)}\{rn}::from_gobject(w_\{i})",
              )
            }
          TBoxed(rp, rn, _, _, _) =>
            if p.nullable {
              cb_args_pub.push("@LinuxRuntime.BoxedHandle?")
              invoke_call_args.push("@LinuxRuntime.adopt_boxed(\{an})")
              wrap_call_args.push(
                "w_\{i}.map(\{qual_pkg(cur_pkg, rp)}\{rn}::from_boxed)",
              )
            } else {
              cb_args_pub.push("@LinuxRuntime.BoxedHandle")
              invoke_call_args.push("@LinuxRuntime.adopt_boxed(\{an}).unwrap()")
              wrap_call_args.push(
                "\{qual_pkg(cur_pkg, rp)}\{rn}::from_boxed(w_\{i})",
              )
            }
          TString(_) =>
            if p.nullable {
              cb_args_pub.push("String?")
              invoke_call_args.push("@LinuxRuntime.string_or_none(\{an})")
              wrap_call_args.push("w_\{i}")
            } else {
              cb_args_pub.push("String")
              invoke_call_args.push(an)
              wrap_call_args.push("w_\{i}")
            }
          TStrv =>
            if p.nullable {
              cb_args_pub.push("Array[String]?")
              invoke_call_args.push("@LinuxRuntime.strv_or_none(\{an})")
              wrap_call_args.push("w_\{i}")
            } else {
              cb_args_pub.push("Array[String]")
              invoke_call_args.push("@LinuxRuntime.strv_to_array(\{an})")
              wrap_call_args.push("w_\{i}")
            }
          TEnum(rp, rn) => {
            cb_args_pub.push("Int")
            invoke_call_args.push(an)
            wrap_call_args.push(
              "\{qual_pkg(cur_pkg, rp)}\{rn}::from_raw(w_\{i})",
            )
          }
          TBitfield(rp, rn) => {
            cb_args_pub.push("UInt")
            invoke_call_args.push(an)
            wrap_call_args.push(
              "\{qual_pkg(cur_pkg, rp)}\{rn}::from_raw(w_\{i})",
            )
          }
          _ => {
            cb_args_pub.push(mbt_type_str(cur_pkg, p.ty, false))
            invoke_call_args.push(an)
            wrap_call_args.push("w_\{i}")
          }
        }
      }
      let body_expr = if cb.ret_ty is TBool {
        "if g(\{comma(invoke_call_args)}) { 1 } else { 0 }"
      } else {
        "g(\{comma(invoke_call_args)})"
      }
      let cb_ret_pub = match cb.ret_ty {
        TBool => "Bool"
        TI32 => "Int"
        _ => "Unit"
      }
      let inner_fn_ty = "(\{comma(cb_args_pub)}) -> \{cb_ret_pub}"
      let dummy_ps : Array[String] = []
      for i in 0..<cb.params.length() {
        dummy_ps.push("_d_\{i}")
      }
      let zero_ret = match cb.ret_ty {
        TBool => "false"
        TI32 => "0"
        _ => "()"
      }
      let cb_ty = callback_mbt_sig(cur_pkg, cb)
      if cb.nullable {
        mbt_buf.write_string("  let cb_has = \{cb.mbt_name} is Some(_)\n")
        mbt_buf.write_string(
          "  let cb_fn : \{cb_ty} = match \{cb.mbt_name} {\n    Some(f) => f\n    None => fn(\{comma(dummy_ps)}) { \{zero_ret} }\n  }\n",
        )
        mbt_buf.write_string(
          "  let cb_wrapped : \{inner_fn_ty} = fn(\{comma(wrap_params)}) { cb_fn(\{comma(wrap_call_args)}) }\n",
        )
        call_args.push("cb_has")
      } else {
        mbt_buf.write_string(
          "  let cb_wrapped : \{inner_fn_ty} = fn(\{comma(wrap_params)}) { (\{cb.mbt_name})(\{comma(wrap_call_args)}) }\n",
        )
        call_args.push("true")
      }
      call_args.push("fn(\{comma(invoke_params)}) { \{body_expr} }")
      call_args.push("cb_wrapped")
    }
    None => ()
  }

  if has_scalar_out {
    let zeros : Array[String] = []
    for _ in 0..<scalar_count {
      zeros.push("0UL")
    }
    mbt_buf.write_string(
      "  let out_buf : FixedArray[UInt64] = [\{comma(zeros)}]\n",
    )
    call_args.push("out_buf")
  }
  if has_ptr_out {
    let zeros : Array[String] = []
    for _ in 0..<ptr_count {
      zeros.push("0UL")
    }
    mbt_buf.write_string(
      "  let out_ptrs : FixedArray[UInt64] = [\{comma(zeros)}]\n",
    )
    call_args.push("out_ptrs")
  }

  let needs_raw = !(ext_ret == "Unit")
  if needs_raw {
    mbt_buf.write_string("  let raw = \{extern_name}(\{comma(call_args)})\n")
  } else {
    mbt_buf.write_string("  \{extern_name}(\{comma(call_args)})\n")
  }
  for k in keep_lines {
    mbt_buf.write_string(k)
    mbt_buf.write_char('\n')
  }
  if c.throws {
    mbt_buf.write_string("  @LinuxRuntime.check_gerror()\n")
  }
  if scalar_fast && c.out_params.length() == 1 {
    match c.out_params[0] {
      OutScalar(op) => {
        let val_expr = out_scalar_decode_expr(cur_pkg, op.ty, 0)
        if c.ret_nullable {
          mbt_buf.write_string("  if raw { Some(\{val_expr}) } else { None }\n")
        } else {
          mbt_buf.write_string("  \{val_expr}\n")
        }
      }
      _ => ()
    }
  } else if scalar_fast {
    let vals : Array[String] = []
    for k in 0..<c.out_params.length() {
      match c.out_params[k] {
        OutScalar(op) => vals.push(out_scalar_decode_expr(cur_pkg, op.ty, k))
        _ => ()
      }
    }
    let tup = "(\{comma(vals)})"
    if c.ret_nullable {
      mbt_buf.write_string("  if raw { Some(\{tup}) } else { None }\n")
    } else {
      mbt_buf.write_string("  \{tup}\n")
    }
  } else if general_out {
    let vals : Array[String] = []
    if has_primary_ret {
      let prim_expr = match c.raw_ret_ty {
        TGObject(rp, rn) => {
          let ctor = "\{qual_pkg(cur_pkg, rp)}\{rn}::from_gobject"
          if c.ret_nullable {
            "@LinuxRuntime.adopt_gobject(raw).map(\{ctor})"
          } else {
            "@LinuxRuntime.adopt_gobject(raw).map(\{ctor}).unwrap()"
          }
        }
        TBoxed(rp, rn, _, _, _) =>
          if conv && is_gbytes(c.raw_ret_ty) {
            if c.ret_nullable {
              "@LinuxRuntime.adopt_boxed(raw).map(@LinuxRuntime.gbytes_to_bytes)"
            } else {
              "@LinuxRuntime.adopt_boxed(raw).map(@LinuxRuntime.gbytes_to_bytes).unwrap()"
            }
          } else {
            let ctor = "\{qual_pkg(cur_pkg, rp)}\{rn}::from_boxed"
            if c.ret_nullable {
              "@LinuxRuntime.adopt_boxed(raw).map(\{ctor})"
            } else {
              "@LinuxRuntime.adopt_boxed(raw).map(\{ctor}).unwrap()"
            }
          }
        TEnum(rp, rn) => "\{qual_pkg(cur_pkg, rp)}\{rn}::from_raw(raw)"
        TBitfield(rp, rn) => "\{qual_pkg(cur_pkg, rp)}\{rn}::from_raw(raw)"
        TString(_) =>
          if c.ret_nullable {
            "@LinuxRuntime.string_or_none(raw)"
          } else {
            "raw"
          }
        TStrv =>
          if c.ret_nullable {
            "@LinuxRuntime.strv_or_none(raw)"
          } else {
            "@LinuxRuntime.strv_to_array(raw)"
          }
        TRetArray(inner, _, _) =>
          match inner {
            TGType =>
              "Array::from_fixed_array(raw).map(@LinuxRuntime.GType::from_raw)"
            _ => "Array::from_fixed_array(raw)"
          }
        TGList(_, inner) =>
          match inner {
            TGObject(rp, rn) =>
              "@LinuxRuntime.glist_objects_to_array(raw, \{qual_pkg(cur_pkg, rp)}\{rn}::from_gobject)"
            TString(_) => "@LinuxRuntime.strv_to_array(raw)"
            _ => "raw"
          }
        TGType => "@LinuxRuntime.GType::from_raw(raw)"
        TSignalHandlerId => "@LinuxRuntime.SignalHandlerId::from_raw(raw)"
        _ => "raw"
      }
      vals.push(prim_expr)
    }
    let mut si = 0
    let mut pi = 0
    for k in 0..<c.out_params.length() {
      match c.out_params[k] {
        OutScalar(op) => {
          vals.push(out_scalar_decode_expr(cur_pkg, op.ty, si))
          si += 1
        }
        OutPtr(op) | OutStruct(op, _, _) as ok => {
          let is_struct = ok is OutStruct(_, _, _)
          let pexpr = match op.ty {
            TString(_) =>
              "@LinuxRuntime.take_utf8_raw(out_ptrs[\{pi}], free_after=\{op.transfer == "full"}).unwrap_or(\"\")"
            TStrv =>
              "@LinuxRuntime.take_strv_raw(out_ptrs[\{pi}], transfer_mode=\{strv_transfer_mode(op.transfer)}).unwrap_or([])"
            TGObject(rp, rn) => {
              let wrap_fn = if op.transfer == "full" {
                "wrap_raw_full"
              } else {
                "wrap_raw_none"
              }
              "@LinuxRuntime.\{wrap_fn}(out_ptrs[\{pi}]).map(\{qual_pkg(cur_pkg, rp)}\{rn}::from_gobject).unwrap()"
            }
            TBoxed(rp, rn, _, _, _) => {
              let hfn = general_box_helpers.get(k).unwrap()
              let tf = if is_struct || op.transfer == "full" {
                "1"
              } else {
                "0"
              }
              if conv && is_gbytes(op.ty) {
                "@LinuxRuntime.adopt_boxed(\{hfn}(out_ptrs[\{pi}], \{tf})).map(@LinuxRuntime.gbytes_to_bytes).unwrap()"
              } else {
                "@LinuxRuntime.adopt_boxed(\{hfn}(out_ptrs[\{pi}], \{tf})).map(\{qual_pkg(cur_pkg, rp)}\{rn}::from_boxed).unwrap()"
              }
            }
            _ => "out_ptrs[\{pi}]"
          }
          vals.push(pexpr)
          pi += 1
        }
      }
    }
    let res_expr = if vals.length() == 1 { vals[0] } else { "(\{comma(vals)})" }
    if !has_primary_ret && c.ret_nullable {
      mbt_buf.write_string("  if raw { Some(\{res_expr}) } else { None }\n")
    } else {
      mbt_buf.write_string("  \{res_expr}\n")
    }
  } else {
    emit_mbt_return_wrap(
      cur_pkg,
      mbt_buf,
      c.ret_ty,
      c.ret_nullable,
      c.c_identifier,
      conv~,
    )
  }
  mbt_buf.write_string("}\n\n")
}

///|
fn emit_async_method(
  cur_pkg : String,
  c_proto_buf : StringBuilder,
  c_body_buf : StringBuilder,
  protos : Map[String, Bool],
  emitted_c_syms : Map[String, Bool],
  emitted_fin_ext : Map[String, Bool],
  mbt_buf : StringBuilder,
  am : ResolvedAsyncMethod,
  owner_name : String,
) -> Unit {
  let c_start = c_stub_sym(cur_pkg, am.start_c_id + "__async_start")
  let c_fin = c_stub_sym(cur_pkg, am.finish_c_id + "__async_finish")
  let ext_start = "c_\{am.start_c_id}_async_start_\{owner_name}"
  let ext_fin = "c_\{am.finish_c_id}_async_finish_\{owner_name}"

  if !emitted_c_syms.contains(c_start) {
    emitted_c_syms.set(c_start, true)
    let proto_slots : Array[String] = []
    let call_slots : Array[String] = []
    for _ in 0..<am.c_arity {
      proto_slots.push("void *")
      call_slots.push("NULL")
    }
    let ffi_args : Array[String] = ["void *self_h"]
    for i in 0..<am.params.length() {
      let p = am.params[i]
      ffi_args.push("\{c_ffi_type_str(p.ty)} arg_\{i}")
    }
    ffi_args.push("uint64_t cb_addr")
    ffi_args.push("uint64_t user_data")

    c_body_buf.write_string(
      "MOONBIT_FFI_EXPORT void \{c_start}(\{comma(ffi_args)}) {\n",
    )
    let cleanup_strs : Array[String] = []
    for i in 0..<am.params.length() {
      emit_c_param_marshal(
        cur_pkg,
        protos,
        c_proto_buf,
        c_body_buf,
        am.params[i],
        i,
        proto_slots,
        call_slots,
        cleanup_strs,
      )
    }
    proto_slots[am.cb_c_pos] = "void *"
    proto_slots[am.userdata_c_pos] = "void *"
    call_slots[am.cb_c_pos] = "(void *)(uintptr_t)cb_addr"
    call_slots[am.userdata_c_pos] = "(void *)(uintptr_t)user_data"

    let start_proto_args : Array[String] = ["void *"]
    let start_call_args : Array[String] = ["linux_unwrap_gobject(self_h)"]
    for s in proto_slots {
      start_proto_args.push(s)
    }
    for s in call_slots {
      start_call_args.push(s)
    }
    emit_c_proto(protos, c_proto_buf, am.start_c_id, "void", start_proto_args)
    c_body_buf.write_string("  {\n    LINUX_GIL_RELEASE_SCOPE;\n")
    c_body_buf.write_string(
      "    \{am.start_c_id}(\{comma(start_call_args)});\n",
    )
    c_body_buf.write_string("  }\n")
    for s in cleanup_strs {
      c_body_buf.write_string("  \{s}\n")
    }
    c_body_buf.write_string("}\n\n")
  }

  if !emitted_c_syms.contains(c_fin) {
    emitted_c_syms.set(c_fin, true)
    let abi_ret = c_abi_type_str(am.ret_ty, true)
    let fin_proto_args : Array[String] = ["void *", "void *"]
    for _ in 0..<am.finish_extra_nulls {
      fin_proto_args.push("void *")
    }
    if am.throws {
      fin_proto_args.push("void **")
    }
    emit_c_proto(protos, c_proto_buf, am.finish_c_id, abi_ret, fin_proto_args)
    let ffi_ret = c_stub_ffi_ret(am.ret_ty)
    c_body_buf.write_string(
      "MOONBIT_FFI_EXPORT \{ffi_ret} \{c_fin}(void *self_h, void *res_h) {\n",
    )
    if am.throws {
      c_body_buf.write_string("  void *gerr = NULL;\n")
    }
    let has_c_ret = !(am.ret_ty is TUnit)
    if has_c_ret {
      c_body_buf.write_string("  \{abi_ret} ret;\n")
    }
    let fin_args_buf = StringBuilder()
    fin_args_buf.write_string(
      "linux_unwrap_gobject(self_h), linux_unwrap_gobject(res_h)",
    )
    for _ in 0..<am.finish_extra_nulls {
      fin_args_buf.write_string(", NULL")
    }
    if am.throws {
      fin_args_buf.write_string(", &gerr")
    }
    let fin_args = fin_args_buf.to_string()
    c_body_buf.write_string("  {\n    LINUX_GIL_RELEASE_SCOPE;\n    ")
    if has_c_ret {
      c_body_buf.write_string("ret = ")
    }
    c_body_buf.write_string("\{am.finish_c_id}(\{fin_args});\n  }\n")
    if am.throws {
      c_body_buf.write_string("  linux_stash_gerror(gerr);\n")
    }
    emit_c_return_wrap(
      cur_pkg,
      protos,
      c_proto_buf,
      c_body_buf,
      am.ret_ty,
      "ret",
      am.ret_nullable,
      am.ret_transfer,
      ffi_ret,
    )
    c_body_buf.write_string("}\n\n")
  }

  // MoonBit extern "C" start & finish
  let borrow_names : Array[String] = ["self_h"]
  let ext_start_params : Array[String] = [
    "self_h : @LinuxRuntime.GObjectHandle",
  ]
  for i in 0..<am.params.length() {
    let p = am.params[i]
    let an = "p_\{i}"
    match p.ty {
      TString(_) | TStrv | TBytes | TGObject(_, _) | TBoxed(_, _, _, _, _) =>
        borrow_names.push(an)
      _ => ()
    }
    ext_start_params.push("\{an} : \{mbt_ffi_type_str(p.ty, false)}")
  }
  ext_start_params.push("cb_addr : UInt64")
  ext_start_params.push("user_data : UInt64")
  mbt_buf.write_string("///|\n")
  mbt_buf.write_string("#borrow(\{comma(borrow_names)})\n")
  mbt_buf.write_string(
    "extern \"C\" fn \{ext_start}(\{comma(ext_start_params)}) -> Unit = \"\{c_start}\"\n\n",
  )

  if !emitted_fin_ext.contains(ext_fin) {
    emitted_fin_ext.set(ext_fin, true)
    let ext_fin_ret = mbt_ffi_type_str(am.ret_ty, true)
    mbt_buf.write_string("///|\n")
    mbt_buf.write_string("#borrow(self_h, res_h)\n")
    mbt_buf.write_string(
      "extern \"C\" fn \{ext_fin}(self_h : @LinuxRuntime.GObjectHandle, res_h : @LinuxRuntime.GObjectHandle) -> \{ext_fin_ret} = \"\{c_fin}\"\n\n",
    )
  }

  // Async trait default impl method
  let styles = param_styles(am.mbt_name, am.params, false)
  let sig_params : Array[String] = ["self"]
  for i in 0..<am.params.length() {
    let p = am.params[i]
    let ty_s = pub_type_str(cur_pkg, p.ty, true, true)
    if styles[i] == 2 {
      sig_params.push("\{p.name}? : \{ty_s}")
    } else if p.nullable {
      sig_params.push("\{p.name} : \{ty_s}?")
    } else {
      sig_params.push("\{p.name} : \{ty_s}")
    }
  }
  mbt_buf.write_string("///|\n")
  mbt_buf.write_string(
    "impl Is\{owner_name} with \{am.mbt_name}(\{comma(sig_params)}) {\n",
  )
  mbt_buf.write_string(
    "  let self_h = self.\{trait_conv_name(cur_pkg, owner_name)}().0\n",
  )
  let call_args : Array[String] = ["self_h"]
  let keep_lines : Array[String] = [
    "  @LinuxRuntime.keep_alive_gobject(self_h)",
  ]
  for i in 0..<am.params.length() {
    let p = am.params[i]
    let vname = "arg_\{i}"
    match p.ty {
      TString(_) => {
        if p.nullable {
          mbt_buf.write_string(
            "  let \{vname} = @LinuxRuntime.string_or_null(\{p.name})\n",
          )
        } else {
          mbt_buf.write_string("  let \{vname} = \{p.name}\n")
        }
        call_args.push(vname)
        keep_lines.push("  @LinuxRuntime.keep_alive_string(\{vname})")
      }
      TStrv => {
        if p.nullable {
          mbt_buf.write_string(
            "  let \{vname} = @LinuxRuntime.strv_or_null(\{p.name})\n",
          )
        } else {
          mbt_buf.write_string(
            "  let \{vname} = @LinuxRuntime.strv_from_array(\{p.name})\n",
          )
        }
        call_args.push(vname)
        keep_lines.push("  @LinuxRuntime.keep_alive_strv(\{vname})")
      }
      TBytes => {
        if p.nullable {
          mbt_buf.write_string(
            "  let \{vname} = @LinuxRuntime.bytes_or_null(\{p.name})\n",
          )
        } else {
          mbt_buf.write_string("  let \{vname} = \{p.name}\n")
        }
        call_args.push(vname)
        keep_lines.push("  @LinuxRuntime.keep_alive_bytes(\{vname})")
      }
      TGObject(_, _) => {
        if am.cancellable_idx is Some(ci) && ci == i && p.nullable {
          mbt_buf.write_string(
            "  let \{vname} = match \{p.name} {\n    Some(c) => @LinuxRuntime.IsGObject::as_gobject(c)\n    None => @LinuxRuntime.new_cancellable()\n  }\n",
          )
        } else if p.nullable {
          mbt_buf.write_string(
            "  let \{vname} = @LinuxRuntime.gobject_or_none(\{p.name}.map(fn(x) { @LinuxRuntime.IsGObject::as_gobject(x) }))\n",
          )
        } else {
          mbt_buf.write_string(
            "  let \{vname} = @LinuxRuntime.IsGObject::as_gobject(\{p.name})\n",
          )
        }
        call_args.push(vname)
        keep_lines.push("  @LinuxRuntime.keep_alive_gobject(\{vname})")
      }
      TBoxed(_, _, _, _, _) => {
        if is_gbytes(p.ty) {
          if p.nullable {
            mbt_buf.write_string(
              "  let \{vname} = @LinuxRuntime.boxed_or_none(\{p.name}.map(@LinuxRuntime.gbytes_from_bytes))\n",
            )
          } else {
            mbt_buf.write_string(
              "  let \{vname} = @LinuxRuntime.gbytes_from_bytes(\{p.name})\n",
            )
          }
        } else if p.nullable {
          mbt_buf.write_string(
            "  let \{vname} = @LinuxRuntime.boxed_or_none(\{p.name}.map(fn(x) { x.as_boxed() }))\n",
          )
        } else {
          mbt_buf.write_string("  let \{vname} = \{p.name}.as_boxed()\n")
        }
        call_args.push(vname)
        keep_lines.push("  @LinuxRuntime.keep_alive_boxed(\{vname})")
      }
      TGType | TSignalHandlerId => call_args.push("\{p.name}.raw()")
      TEnum(_, _) => call_args.push("\{p.name}.to_raw()")
      TBitfield(_, _) =>
        if styles[i] == 2 && !p.nullable {
          call_args.push("match \{p.name} { Some(f) => f.raw; None => 0U }")
        } else {
          call_args.push("\{p.name}.raw")
        }
      TI32 if styles[i] == 2 => call_args.push("\{p.name}.unwrap_or(0)")
      _ => call_args.push(p.name)
    }
  }
  mbt_buf.write_string("  let box_ = @LinuxRuntime.GioAsyncBox::new()\n")
  call_args.push("box_.callback_addr()")
  call_args.push("box_.retain_userdata()")
  mbt_buf.write_string("  \{ext_start}(\{comma(call_args)})\n")
  for k in keep_lines {
    mbt_buf.write_string(k)
    mbt_buf.write_char('\n')
  }
  match am.cancellable_idx {
    Some(ci) =>
      mbt_buf.write_string("  let res = box_.wait(cancellable=arg_\{ci})\n")
    None => mbt_buf.write_string("  let res = box_.wait()\n")
  }
  if am.ret_ty is TUnit {
    mbt_buf.write_string("  \{ext_fin}(self_h, res)\n")
  } else {
    mbt_buf.write_string("  let raw = \{ext_fin}(self_h, res)\n")
  }
  mbt_buf.write_string("  @LinuxRuntime.keep_alive_gobject(self_h)\n")
  mbt_buf.write_string("  @LinuxRuntime.keep_alive_gobject(res)\n")
  if am.throws {
    mbt_buf.write_string("  @LinuxRuntime.check_gerror()\n")
  }
  emit_mbt_return_wrap(
    cur_pkg,
    mbt_buf,
    am.ret_ty,
    am.ret_nullable,
    am.finish_c_id,
  )
  mbt_buf.write_string("}\n\n")
}

///|
fn is_i32_signal_ty(ty : MbtTypeKind) -> Bool {
  ty is TI32 || ty is TEnum(_, _)
}

///|
fn is_u32_signal_ty(ty : MbtTypeKind) -> Bool {
  ty is TU32 || ty is TBitfield(_, _)
}

///|
fn is_gobj_signal_ty(ty : MbtTypeKind) -> Bool {
  ty is TGObject(_, _)
}

///|
fn shared_signal_connect_sym(sig : ResolvedSignal) -> String? {
  for p in sig.params {
    if p.transfer == "out_borrowed" {
      return None
    }
  }
  let is_bool_ret = match sig.ret_ty {
    TBool => true
    TUnit => false
    _ => return None
  }
  match sig.params {
    [] =>
      Some(
        if is_bool_ret {
          "linux_sig_connect_bool"
        } else {
          "linux_sig_connect_void"
        },
      )
    [p0] =>
      if is_gobj_signal_ty(p0.ty) {
        Some(
          if is_bool_ret {
            "linux_sig_connect_bool_obj"
          } else {
            "linux_sig_connect_void_obj"
          },
        )
      } else if p0.ty is TString(_) {
        if is_bool_ret {
          if p0.nullable {
            None
          } else {
            Some("linux_sig_connect_bool_str")
          }
        } else if p0.nullable {
          Some("linux_sig_connect_void_str_opt")
        } else {
          Some("linux_sig_connect_void_str")
        }
      } else if !is_bool_ret {
        if p0.ty is TBool {
          Some("linux_sig_connect_void_bool")
        } else if is_i32_signal_ty(p0.ty) {
          Some("linux_sig_connect_void_i32")
        } else if is_u32_signal_ty(p0.ty) {
          Some("linux_sig_connect_void_u32")
        } else if p0.ty is TF64 {
          Some("linux_sig_connect_void_f64")
        } else {
          None
        }
      } else {
        None
      }
    [p0, p1] =>
      if is_gobj_signal_ty(p0.ty) && is_gobj_signal_ty(p1.ty) {
        Some(
          if is_bool_ret {
            "linux_sig_connect_bool_obj_obj"
          } else {
            "linux_sig_connect_void_obj_obj"
          },
        )
      } else if is_gobj_signal_ty(p0.ty) && is_i32_signal_ty(p1.ty) {
        Some(
          if is_bool_ret {
            "linux_sig_connect_bool_obj_i32"
          } else {
            "linux_sig_connect_void_obj_i32"
          },
        )
      } else if is_gobj_signal_ty(p0.ty) && is_u32_signal_ty(p1.ty) {
        Some(
          if is_bool_ret {
            "linux_sig_connect_bool_obj_u32"
          } else {
            "linux_sig_connect_void_obj_u32"
          },
        )
      } else if !is_bool_ret {
        if is_i32_signal_ty(p0.ty) && is_i32_signal_ty(p1.ty) {
          Some("linux_sig_connect_void_i32_i32")
        } else if p0.ty is TF64 && p1.ty is TF64 {
          Some("linux_sig_connect_void_f64_f64")
        } else if is_i32_signal_ty(p0.ty) && is_gobj_signal_ty(p1.ty) {
          Some("linux_sig_connect_void_i32_obj")
        } else {
          None
        }
      } else {
        None
      }
    [p0, p1, p2] =>
      if !is_bool_ret &&
        is_u32_signal_ty(p0.ty) &&
        is_u32_signal_ty(p1.ty) &&
        is_u32_signal_ty(p2.ty) {
        Some("linux_sig_connect_void_u32_u32_u32")
      } else {
        None
      }
    _ => None
  }
}

///|
fn emit_signal_trampoline_c(
  cur_pkg : String,
  c_proto_buf : StringBuilder,
  c_body_buf : StringBuilder,
  protos : Map[String, Bool],
  emitted_sigs : Map[String, Bool],
  sig : ResolvedSignal,
) -> (String, String) {
  let key = signal_sig_key(sig)
  match shared_signal_connect_sym(sig) {
    Some(shared_sym) => return (key, shared_sym)
    None => ()
  }
  let c_conn = "mbt_\{cur_pkg.to_lower()}_connect_\{key}"
  let c_tramp = "mbt_\{cur_pkg.to_lower()}_tramp_\{key}"
  if emitted_sigs.contains(key) {
    return (key, c_conn)
  }
  emitted_sigs.set(key, true)

  let (c_ret, fn_ret, null_ret) = match sig.ret_ty {
    TUnit => ("void", "void", "return;")
    TBool => ("int", "int32_t", "return 0;")
    TI8
    | TI16
    | TI32
    | TEnum(_, _)
    | TU8
    | TU16
    | TU32
    | TBitfield(_, _)
    | TI64
    | TU64
    | TGType
    | TF32
    | TF64 =>
      (
        c_abi_type_str(sig.ret_ty, false),
        c_ffi_type_str(sig.ret_ty),
        "return 0;",
      )
    TString(_) => ("char *", "moonbit_string_t", "return NULL;")
    TGObject(_, _) | TBoxed(_, _, _, _, _) =>
      ("void *", "void *", "return NULL;")
    _ => ("void", "void", "return;")
  }
  let tramp_params : Array[String] = ["void *inst"]
  let ffi_cb_params : Array[String] = ["void *", "void *"]
  let ffi_cb_args : Array[String] = ["closure", "a_self"]
  let conv_lines : Array[String] = [
    "  void *a_self = linux_wrap_gobject_none(inst);",
  ]
  let post_lines : Array[String] = []

  for i in 0..<sig.params.length() {
    let p = sig.params[i]
    tramp_params.push("\{c_abi_type_str(p.ty, false)} p_\{i}")
    match p.ty {
      TGObject(_, _) => {
        ffi_cb_params.push("void *")
        conv_lines.push("  void *a_\{i} = linux_wrap_gobject_none(p_\{i});")
        ffi_cb_args.push("a_\{i}")
      }
      TBoxed(_, _, gt, cfn, ffn) => {
        ffi_cb_params.push("void *")
        if p.transfer == "out_borrowed" {
          conv_lines.push(
            "  void *a_\{i} = linux_wrap_boxed(p_\{i}, 0, NULL, NULL, 1);",
          )
          conv_lines.push("  moonbit_incref(a_\{i});")
          post_lines.push("  linux_disarm_borrowed_boxed(a_\{i});")
          post_lines.push("  moonbit_decref(a_\{i});")
        } else {
          let (gt_expr, cfn_expr, ffn_expr) = boxed_copy_free_c_exprs(
            cur_pkg, protos, c_proto_buf, c_body_buf, gt, cfn, ffn,
          )
          conv_lines.push(
            "  void *a_\{i} = linux_wrap_boxed(p_\{i}, \{gt_expr}, \{cfn_expr}, \{ffn_expr}, 0);",
          )
        }
        ffi_cb_args.push("a_\{i}")
      }
      TString(_) => {
        ffi_cb_params.push("moonbit_string_t")
        if p.nullable {
          conv_lines.push(
            "  moonbit_string_t a_\{i} = linux_utf8_to_string(p_\{i}, 0);",
          )
        } else {
          conv_lines.push(
            "  moonbit_string_t a_\{i} = linux_utf8_to_string_nonnull(p_\{i}, 0);",
          )
        }
        ffi_cb_args.push("a_\{i}")
      }
      TStrv => {
        ffi_cb_params.push("void *")
        if p.nullable {
          conv_lines.push(
            "  void *a_\{i} = linux_strv_to_mbt((char **)p_\{i}, 0);",
          )
        } else {
          conv_lines.push(
            "  void *a_\{i} = linux_strv_to_mbt_nonnull((char **)p_\{i}, 0);",
          )
        }
        ffi_cb_args.push("a_\{i}")
      }
      TBool => {
        ffi_cb_params.push("int32_t")
        conv_lines.push("  int32_t a_\{i} = p_\{i} ? 1 : 0;")
        ffi_cb_args.push("a_\{i}")
      }
      _ => {
        ffi_cb_params.push(c_ffi_type_str(p.ty))
        ffi_cb_args.push("(\{c_ffi_type_str(p.ty)})p_\{i}")
      }
    }
  }
  tramp_params.push("void *data")

  c_body_buf.write_string(
    "static \{c_ret} \{c_tramp}(\{comma(tramp_params)}) {\n",
  )
  c_body_buf.write_string("  LINUX_GIL_HOLD_SCOPE;\n")
  c_body_buf.write_string("  void *closure = linux_cb_closure(data);\n")
  c_body_buf.write_string("  if (closure == NULL) { \{null_ret} }\n")
  for line in conv_lines {
    c_body_buf.write_string(line)
    c_body_buf.write_char('\n')
  }
  c_body_buf.write_string("  moonbit_incref(closure);\n")
  let call_expr = "((\{fn_ret} (*)(\{comma(ffi_cb_params)}))linux_cb_invoke(data))(\{comma(ffi_cb_args)})"
  match sig.ret_ty {
    TUnit => {
      c_body_buf.write_string("  \{call_expr};\n")
      c_body_buf.write_string("  moonbit_decref(closure);\n")
      for pl in post_lines {
        c_body_buf.write_string("\{pl}\n")
      }
    }
    TString(_) => {
      c_body_buf.write_string("  moonbit_string_t r = \{call_expr};\n")
      c_body_buf.write_string("  moonbit_decref(closure);\n")
      for pl in post_lines {
        c_body_buf.write_string("\{pl}\n")
      }
      c_body_buf.write_string("  char *ret_c = linux_string_to_gstrdup(r);\n")
      c_body_buf.write_string("  moonbit_decref(r);\n")
      c_body_buf.write_string("  return ret_c;\n")
    }
    TGObject(_, _) => {
      c_body_buf.write_string("  void *r = \{call_expr};\n")
      c_body_buf.write_string("  moonbit_decref(closure);\n")
      for pl in post_lines {
        c_body_buf.write_string("\{pl}\n")
      }
      c_body_buf.write_string(
        "  void *ret_o = linux_ref_if_nonnull(linux_unwrap_gobject(r));\n",
      )
      c_body_buf.write_string("  moonbit_decref(r);\n")
      c_body_buf.write_string("  return ret_o;\n")
    }
    TBoxed(_, _, gt, cfn, _) => {
      let copy_stmt = if !cfn.is_empty() {
        if cfn.has_prefix("__memcopy__:") {
          let mfn = ensure_memcopy_helper(
            cur_pkg,
            protos,
            c_proto_buf,
            cfn[12:].to_owned(),
          )
          "ret_b = \{mfn}(rp);"
        } else {
          emit_c_proto(protos, c_proto_buf, cfn, "void *", ["void *"])
          "ret_b = \{cfn}(rp);"
        }
      } else if !gt.is_empty() {
        emit_c_proto(protos, c_proto_buf, gt, "size_t", [])
        emit_c_proto(protos, c_proto_buf, "g_boxed_copy", "void *", [
          "size_t", "const void *",
        ])
        "ret_b = g_boxed_copy(\{gt}(), rp);"
      } else {
        "ret_b = rp;"
      }
      c_body_buf.write_string("  void *r = \{call_expr};\n")
      c_body_buf.write_string("  moonbit_decref(closure);\n")
      for pl in post_lines {
        c_body_buf.write_string("\{pl}\n")
      }
      c_body_buf.write_string("  void *rp = linux_unwrap_boxed(r);\n")
      c_body_buf.write_string("  void *ret_b = NULL;\n")
      c_body_buf.write_string("  if (rp != NULL) { \{copy_stmt} }\n")
      c_body_buf.write_string("  moonbit_decref(r);\n")
      c_body_buf.write_string("  return ret_b;\n")
    }
    _ => {
      c_body_buf.write_string("  \{fn_ret} r = \{call_expr};\n")
      c_body_buf.write_string("  moonbit_decref(closure);\n")
      for pl in post_lines {
        c_body_buf.write_string("\{pl}\n")
      }
      c_body_buf.write_string("  return (\{c_ret})r;\n")
    }
  }
  c_body_buf.write_string("}\n\n")

  c_body_buf.write_string(
    "MOONBIT_FFI_EXPORT uint64_t \{c_conn}(void *wrapped, moonbit_string_t name, void *invoke, void *closure, int32_t after) {\n",
  )
  c_body_buf.write_string(
    "  return linux_signal_connect(wrapped, name, (void *)\{c_tramp}, invoke, closure, after);\n",
  )
  c_body_buf.write_string("}\n\n")

  (key, c_conn)
}

///|
fn emit_signal_mbt(
  cur_pkg : String,
  mbt_buf : StringBuilder,
  emitted_ext : Map[String, Bool],
  sig : ResolvedSignal,
  c_conn : String,
  key : String,
  owner_name : String,
) -> Unit {
  let ext_name = "c_connect_sig_\{key}"
  let cb_args_pub : Array[String] = ["@LinuxRuntime.GObjectHandle"]
  let cb_args_ffi : Array[String] = ["@LinuxRuntime.NullableHandle"]
  let invoke_params : Array[String] = ["g", "x_self"]
  let invoke_call_args : Array[String] = [
    "@LinuxRuntime.adopt_gobject(x_self).unwrap()",
  ]
  let wrap_params : Array[String] = ["w_self"]
  let wrap_call_args : Array[String] = ["\{owner_name}::from_gobject(w_self)"]

  for i in 0..<sig.params.length() {
    let p = sig.params[i]
    let ffi_t = mbt_ffi_type_str(p.ty, true)
    cb_args_ffi.push(ffi_t)
    let an = "x_\{i}"
    invoke_params.push(an)
    wrap_params.push("w_\{i}")
    match p.ty {
      TGObject(rp, rn) =>
        if p.nullable {
          cb_args_pub.push("@LinuxRuntime.GObjectHandle?")
          invoke_call_args.push("@LinuxRuntime.adopt_gobject(\{an})")
          wrap_call_args.push(
            "w_\{i}.map(\{qual_pkg(cur_pkg, rp)}\{rn}::from_gobject)",
          )
        } else {
          cb_args_pub.push("@LinuxRuntime.GObjectHandle")
          invoke_call_args.push("@LinuxRuntime.adopt_gobject(\{an}).unwrap()")
          wrap_call_args.push(
            "\{qual_pkg(cur_pkg, rp)}\{rn}::from_gobject(w_\{i})",
          )
        }
      TBoxed(rp, rn, _, _, _) =>
        if p.nullable {
          cb_args_pub.push("@LinuxRuntime.BoxedHandle?")
          invoke_call_args.push("@LinuxRuntime.adopt_boxed(\{an})")
          wrap_call_args.push(
            "w_\{i}.map(\{qual_pkg(cur_pkg, rp)}\{rn}::from_boxed)",
          )
        } else {
          cb_args_pub.push("@LinuxRuntime.BoxedHandle")
          invoke_call_args.push("@LinuxRuntime.adopt_boxed(\{an}).unwrap()")
          wrap_call_args.push(
            "\{qual_pkg(cur_pkg, rp)}\{rn}::from_boxed(w_\{i})",
          )
        }
      TString(_) =>
        if p.nullable {
          cb_args_pub.push("String?")
          invoke_call_args.push("@LinuxRuntime.string_or_none(\{an})")
          wrap_call_args.push("w_\{i}")
        } else {
          cb_args_pub.push("String")
          invoke_call_args.push(an)
          wrap_call_args.push("w_\{i}")
        }
      TStrv =>
        if p.nullable {
          cb_args_pub.push("Array[String]?")
          invoke_call_args.push("@LinuxRuntime.strv_or_none(\{an})")
          wrap_call_args.push("w_\{i}")
        } else {
          cb_args_pub.push("Array[String]")
          invoke_call_args.push("@LinuxRuntime.strv_to_array(\{an})")
          wrap_call_args.push("w_\{i}")
        }
      TEnum(rp, rn) => {
        cb_args_pub.push("Int")
        invoke_call_args.push(an)
        wrap_call_args.push("\{qual_pkg(cur_pkg, rp)}\{rn}::from_raw(w_\{i})")
      }
      TBitfield(rp, rn) => {
        cb_args_pub.push("UInt")
        invoke_call_args.push(an)
        wrap_call_args.push("\{qual_pkg(cur_pkg, rp)}\{rn}::from_raw(w_\{i})")
      }
      _ => {
        cb_args_pub.push(mbt_type_str(cur_pkg, p.ty, false))
        invoke_call_args.push(an)
        wrap_call_args.push("w_\{i}")
      }
    }
  }
  let cb_ret_ffi = signal_ret_ffi_mbt_str(sig.ret_ty)
  let cb_ret_pub = match sig.ret_ty {
    TUnit => "Unit"
    TBool => "Bool"
    TEnum(_, _) => "Int"
    TBitfield(_, _) => "UInt"
    TGType | TSignalHandlerId => "UInt64"
    TGObject(_, _) => "@LinuxRuntime.GObjectHandle"
    TBoxed(_, _, _, _, _) => "@LinuxRuntime.BoxedHandle"
    _ => cb_ret_ffi
  }
  let cb_fn_ty = "(\{comma(cb_args_pub)}) -> \{cb_ret_pub}"
  let invoke_ty_args = "(\{cb_fn_ty}, \{comma(cb_args_ffi)}) -> \{cb_ret_ffi}"

  if !emitted_ext.contains(ext_name) {
    emitted_ext.set(ext_name, true)
    mbt_buf.write_string("///|\n")
    mbt_buf.write_string("#borrow(obj, name, closure)\n")
    mbt_buf.write_string("extern \"C\" fn \{ext_name}(\n")
    mbt_buf.write_string("  obj : @LinuxRuntime.GObjectHandle,\n")
    mbt_buf.write_string("  name : String,\n")
    mbt_buf.write_string("  invoke : FuncRef[\{invoke_ty_args}],\n")
    mbt_buf.write_string("  closure : \{cb_fn_ty},\n")
    mbt_buf.write_string("  after : Bool,\n")
    mbt_buf.write_string(") -> UInt64 = \"\{c_conn}\"\n\n")
  }

  mbt_buf.write_string("///|\n")
  if sig.detailed {
    mbt_buf.write_string(
      "impl Is\{owner_name} with \{sig.mbt_name}(self, f, detail?, after?) {\n",
    )
    mbt_buf.write_string(
      "  let sig = match detail {\n    Some(d) => if d.is_empty() { \"\{sig.gir_name}\" } else { \"\{sig.gir_name}::\\{d}\" }\n    None => \"\{sig.gir_name}\"\n  }\n",
    )
  } else {
    mbt_buf.write_string(
      "impl Is\{owner_name} with \{sig.mbt_name}(self, f, after?) {\n",
    )
    mbt_buf.write_string("  let sig = \"\{sig.gir_name}\"\n")
  }
  mbt_buf.write_string(
    "  let h = self.\{trait_conv_name(cur_pkg, owner_name)}().0\n",
  )
  mbt_buf.write_string(
    "  let aft = match after {\n    Some(v) => v\n    None => false\n  }\n",
  )
  let body_expr = if sig.ret_ty is TBool {
    "if g(\{comma(invoke_call_args)}) { 1 } else { 0 }"
  } else {
    "g(\{comma(invoke_call_args)})"
  }
  let wrap_call = "f(\{comma(wrap_call_args)})"
  let wrap_ret_expr = match sig.ret_ty {
    TEnum(_, _) => "\{wrap_call}.to_raw()"
    TBitfield(_, _) => "\{wrap_call}.raw"
    TGType => "\{wrap_call}.raw()"
    TGObject(_, _) =>
      "@LinuxRuntime.gobject_or_none(\{wrap_call}.map(fn(x) { @LinuxRuntime.IsGObject::as_gobject(x) }))"
    TBoxed(_, _, _, _, _) =>
      "@LinuxRuntime.boxed_or_none(\{wrap_call}.map(fn(x) { x.as_boxed() }))"
    _ => wrap_call
  }
  let cb_arg = "fn(\{comma(wrap_params)}) { \{wrap_ret_expr} }"
  mbt_buf.write_string(
    "  let raw_id = \{ext_name}(h, sig, fn(\{comma(invoke_params)}) { \{body_expr} }, \{cb_arg}, aft)\n",
  )
  mbt_buf.write_string("  @LinuxRuntime.keep_alive_gobject(h)\n")
  mbt_buf.write_string("  @LinuxRuntime.SignalHandlerId::from_raw(raw_id)\n")
  mbt_buf.write_string("}\n\n")
}

///|
/// Emit the `.generated.c` and `.generated.mbt` text for `resolved`.
pub fn emit_package_sources(
  resolved : ResolvedPackage,
  trait_methods : Map[String, Array[String]],
  trait_signals~ : Map[String, Array[(ResolvedSignal, String)]] = Map([]),
  extra_imports~ : Map[String, Bool] = Map([]),
) -> (String, String) {
  let pkg = resolved.cfg.pkg
  let c_proto = StringBuilder()
  let c_body = StringBuilder()
  let protos : Map[String, Bool] = Map([])
  let emitted_c_syms : Map[String, Bool] = Map([])
  let emitted_cbs : Map[String, String] = Map([])
  let emitted_sigs : Map[String, Bool] = Map([])
  let emitted_sig_ext : Map[String, Bool] = Map([])
  let emitted_fin_ext : Map[String, Bool] = Map([])

  c_proto.write_string("/* Generated by LinuxTools. Do not edit. */\n\n")
  if !resolved.cfg.lazy_dlopen.is_empty() {
    c_proto.write_string("#ifndef _GNU_SOURCE\n#define _GNU_SOURCE\n#endif\n")
    c_proto.write_string("#include <dlfcn.h>\n")
    c_proto.write_string("#include <pthread.h>\n")
  }
  c_proto.write_string("#include <moonbit.h>\n")
  c_proto.write_string("#include <stddef.h>\n")
  c_proto.write_string("#include <stdint.h>\n")
  c_proto.write_string("#include <stdlib.h>\n")
  c_proto.write_string("#include <string.h>\n\n")
  c_proto.write_string("int32_t linux_gil_release(void);\n")
  c_proto.write_string("void linux_gil_restore_ptr(int32_t *token);\n")
  c_proto.write_string("int32_t linux_gil_enter(void);\n")
  c_proto.write_string("void linux_gil_exit_ptr(int32_t *acquired);\n")
  c_proto.write_string(
    "#define LINUX_GIL_RELEASE_SCOPE int32_t linux_gil_tok_ __attribute__((cleanup(linux_gil_restore_ptr), unused)) = linux_gil_release()\n",
  )
  c_proto.write_string(
    "#define LINUX_GIL_HOLD_SCOPE int32_t linux_gil_acq_ __attribute__((cleanup(linux_gil_exit_ptr), unused)) = linux_gil_enter()\n",
  )
  c_proto.write_string("void *linux_wrap_gobject_full(void *obj);\n")
  c_proto.write_string("void *linux_wrap_gobject_none(void *obj);\n")
  c_proto.write_string("void *linux_unwrap_gobject(void *wrapped);\n")
  c_proto.write_string("void *g_object_ref(void *);\n")
  protos.set("g_object_ref", true)
  c_proto.write_string(
    "static inline void *linux_ref_if_nonnull(void *p) { return p != NULL ? g_object_ref(p) : NULL; }\n",
  )
  c_proto.write_string(
    "void *linux_wrap_boxed(void *ptr, size_t gtype, void *copy_fn, void *free_fn, int32_t transfer_full);\n",
  )
  c_proto.write_string("void *linux_unwrap_boxed(void *wrapped);\n")
  c_proto.write_string("moonbit_string_t linux_null_string(void);\n")
  c_proto.write_string(
    "char *linux_string_to_utf8_buf(moonbit_string_t s, char *stack_buf, size_t stack_cap);\n",
  )
  c_proto.write_string(
    "typedef struct { char buf[256]; char *ptr; } mbt_str_tmp_t;\n",
  )
  c_proto.write_string(
    "static inline void mbt_str_drop(mbt_str_tmp_t *t) { if (t->ptr != NULL && t->ptr != t->buf) { free(t->ptr); } }\n",
  )
  c_proto.write_string(
    "#define MBT_STR_TMP(name, s) mbt_str_tmp_t name##_tmp __attribute__((cleanup(mbt_str_drop), unused)); name##_tmp.ptr = linux_string_to_utf8_buf((s), name##_tmp.buf, sizeof(name##_tmp.buf)); char *name = name##_tmp.ptr\n",
  )
  c_proto.write_string("char *linux_string_to_utf8(moonbit_string_t s);\n")
  c_proto.write_string(
    "moonbit_string_t linux_utf8_to_string(const char *p, int32_t free_after);\n",
  )
  c_proto.write_string(
    "moonbit_string_t linux_utf8_to_string_nonnull(const char *p, int32_t free_after);\n",
  )
  c_proto.write_string("const void *linux_bytes_ptr(moonbit_bytes_t b);\n")
  c_proto.write_string("size_t linux_bytes_len(moonbit_bytes_t b);\n")
  c_proto.write_string("void *linux_null_strv(void);\n")
  c_proto.write_string("char **linux_strv_from_mbt(void *arr);\n")
  c_proto.write_string("void linux_strv_free_temp(char **strv);\n")
  c_proto.write_string(
    "void *linux_strv_to_mbt(char **strv, int32_t transfer_mode);\n",
  )
  c_proto.write_string(
    "void *linux_strv_to_mbt_nonnull(char **strv, int32_t transfer_mode);\n",
  )
  c_proto.write_string(
    "void *linux_glist_to_gobject_array(void *list, int32_t is_slist, int32_t elem_transfer_full, int32_t free_list);\n",
  )
  c_proto.write_string(
    "void *linux_glist_to_string_array(void *list, int32_t is_slist, int32_t elem_transfer_full, int32_t free_list);\n",
  )
  c_proto.write_string("void linux_stash_gerror(void *gerror);\n")
  c_proto.write_string(
    "typedef struct linux_cb { void *invoke; void *closure; } linux_cb;\n",
  )
  c_proto.write_string("linux_cb *linux_cb_new(void *invoke, void *closure);\n")
  c_proto.write_string("void linux_cb_destroy_notify(void *data);\n")
  c_proto.write_string("void *linux_cb_closure(void *data);\n")
  c_proto.write_string("void *linux_cb_invoke(void *data);\n")
  c_proto.write_string(
    "void *linux_wrap_boxed_addr(uint64_t addr, size_t gtype, void *copy_fn, void *free_fn, int32_t transfer_full);\n",
  )
  c_proto.write_string("void *linux_boxed_alloc0(size_t size);\n")
  c_proto.write_string("void linux_boxed_free_gfree(void *ptr);\n")
  c_proto.write_string("void linux_disarm_borrowed_boxed(void *wrapped);\n")
  c_proto.write_string("char *linux_string_to_gstrdup(moonbit_string_t s);\n")
  c_proto.write_string(
    "void **linux_pack_gobject_array(void *arr, int32_t transfer_full, size_t *out_len);\n",
  )
  c_proto.write_string(
    "void *linux_pack_boxed_array(void *arr, size_t elem_size, size_t fixed_count, size_t *out_len);\n",
  )
  c_proto.write_string(
    "void *linux_f32_array_to_mbt(const float *p, size_t n, int32_t transfer_full);\n",
  )
  c_proto.write_string(
    "void *linux_gtype_array_to_mbt(const size_t *p, size_t n, int32_t transfer_full);\n",
  )
  c_proto.write_string(
    "void *linux_strv_n_to_mbt(const char *const *p, size_t n, int32_t transfer_mode);\n",
  )
  c_proto.write_string("void *linux_fixed_bytes_ptr(void *arr);\n")
  c_proto.write_string(
    "uint64_t linux_signal_connect(void *wrapped, moonbit_string_t detailed, void *tramp, void *invoke, void *closure, int32_t after);\n\n",
  )

  if !resolved.cfg.lazy_dlopen.is_empty() {
    let esc_soname = resolved.cfg.lazy_dlopen
      .replace(old="\\", new="\\\\")
      .replace(old="\"", new="\\\"")
    c_proto.write_string("static void *mbt_dl_handle = NULL;\n")
    c_proto.write_string(
      "static pthread_once_t mbt_dl_once = PTHREAD_ONCE_INIT;\n",
    )
    c_proto.write_string("static void mbt_dl_init(void) {\n")
    c_proto.write_string("  (void)dlerror();\n")
    c_proto.write_string(
      "  void *h = dlopen(\"\{esc_soname}\", RTLD_LAZY | RTLD_LOCAL);\n",
    )
    c_proto.write_string(
      "  __atomic_store_n(&mbt_dl_handle, h, __ATOMIC_RELEASE);\n",
    )
    c_proto.write_string("}\n")
    c_proto.write_string("static inline int32_t mbt_dl_ensure(void) {\n")
    c_proto.write_string("  pthread_once(&mbt_dl_once, mbt_dl_init);\n")
    c_proto.write_string(
      "  return __atomic_load_n(&mbt_dl_handle, __ATOMIC_ACQUIRE) != NULL ? 1 : 0;\n",
    )
    c_proto.write_string("}\n")
    let stem = if resolved.cfg.stem.is_empty() {
      pkg.to_lower()
    } else {
      resolved.cfg.stem
    }
    c_proto.write_string(
      "MOONBIT_FFI_EXPORT int32_t mbt_\{stem}_is_available(void) {\n",
    )
    c_proto.write_string("  return mbt_dl_ensure();\n")
    c_proto.write_string("}\n\n")
    let mark_lazy = fn(sym : String) {
      if !sym.is_empty() &&
        sym != "intern" &&
        sym != "g_object_ref" &&
        sym != "g_boxed_copy" &&
        sym != "g_boxed_free" &&
        sym != "g_free" &&
        !sym.has_prefix("__memcopy__:") {
        protos.set("__lazy__:" + sym, true)
      }
    }
    for cl in resolved.classes {
      mark_lazy(cl.get_type_fn)
      for c in cl.constructors {
        mark_lazy(c.c_identifier)
      }
      for m in cl.methods {
        mark_lazy(m.c_identifier)
      }
      for f in cl.functions {
        mark_lazy(f.c_identifier)
      }
      for am in cl.async_methods {
        mark_lazy(am.start_c_id)
        mark_lazy(am.finish_c_id)
      }
    }
    for rec in resolved.records {
      mark_lazy(rec.get_type_fn)
      mark_lazy(rec.copy_fn)
      mark_lazy(rec.free_fn)
      for c in rec.constructors {
        mark_lazy(c.c_identifier)
      }
      for m in rec.methods {
        mark_lazy(m.c_identifier)
      }
      for f in rec.functions {
        mark_lazy(f.c_identifier)
      }
    }
    for en in resolved.enums {
      for f in en.functions {
        mark_lazy(f.c_identifier)
      }
    }
    for f in resolved.functions {
      mark_lazy(f.c_identifier)
    }
  }

  let mbt = StringBuilder()
  mbt.write_string(
    "// Generated by LinuxTools from \{resolved.cfg.gir}. Do not edit.\n\n",
  )

  // Constants
  for cn in resolved.constants {
    write_doc_comment(
      mbt,
      if cn.doc.trim().is_empty() {
        "`\{cn.mbt_name}` (GIR constant)."
      } else {
        cn.doc
      },
      "",
      "",
    )
    match cn.ty {
      TString(_) => {
        let esc = cn.raw_value
          .replace(old="\\", new="\\\\")
          .replace(old="\"", new="\\\"")
          .replace(old="\n", new="\\n")
        mbt.write_string("pub const \{cn.mbt_name} : String = \"\{esc}\"\n\n")
      }
      TI32 =>
        mbt.write_string("pub const \{cn.mbt_name} : Int = \{cn.raw_value}\n\n")
      TU32 =>
        mbt.write_string(
          "pub const \{cn.mbt_name} : UInt = \{cn.raw_value}U\n\n",
        )
      TI64 =>
        mbt.write_string(
          "pub const \{cn.mbt_name} : Int64 = \{cn.raw_value}L\n\n",
        )
      TBool =>
        mbt.write_string(
          "pub const \{cn.mbt_name} : Bool = \{cn.raw_value}\n\n",
        )
      _ => ()
    }
  }

  // Enums and Bitfields
  for en in resolved.enums {
    let docs_url = docs_url_for(
      resolved.cfg,
      "enum",
      en.name,
      en.c_type,
      "",
      "",
    )
    if en.is_bitfield {
      let bf_url = docs_url_for(
        resolved.cfg,
        "flags",
        en.name,
        en.c_type,
        "",
        "",
      )
      write_doc_comment(mbt, en.doc, bf_url, "")
      mbt.write_string("pub(all) struct \{en.name} {\n  raw : UInt\n}\n\n")
      write_doc1(mbt, "Wrap raw `\{en.c_type}` bits.")
      mbt.write_string(
        "pub fn \{en.name}::from_raw(raw : UInt) -> \{en.name} {\n  { raw, }\n}\n\n",
      )
      write_doc1(mbt, "No flags set.")
      mbt.write_string(
        "pub fn \{en.name}::empty() -> \{en.name} {\n  { raw: 0U }\n}\n\n",
      )
      write_doc1(mbt, "`true` when every bit of `flag` is set.")
      mbt.write_string(
        "pub fn \{en.name}::contains(self : \{en.name}, flag : \{en.name}) -> Bool {\n  (self.raw & flag.raw) == flag.raw\n}\n\n",
      )
      write_doc1(mbt, "`true` when any bit of `flag` is set.")
      mbt.write_string(
        "pub fn \{en.name}::intersects(self : \{en.name}, flag : \{en.name}) -> Bool {\n  (self.raw & flag.raw) != 0U\n}\n\n",
      )
      write_doc1(mbt, "`true` when no flag is set.")
      mbt.write_string(
        "pub fn \{en.name}::is_empty(self : \{en.name}) -> Bool {\n  self.raw == 0U\n}\n\n",
      )
      write_doc1(mbt, "Return `self` with every bit in `flag` cleared.")
      mbt.write_string(
        "pub fn \{en.name}::without(self : \{en.name}, flag : \{en.name}) -> \{en.name} {\n  { raw: self.raw & flag.raw.lnot() }\n}\n\n",
      )
      mbt.write_string("///|\n")
      mbt.write_string(
        "pub impl BitOr for \{en.name} with lor(self, other) {\n  { raw: self.raw | other.raw }\n}\n\n",
      )
      mbt.write_string("///|\n")
      mbt.write_string("pub extend \{en.name} with BitOr::{lor}\n\n")
      mbt.write_string("///|\n")
      mbt.write_string(
        "pub impl BitAnd for \{en.name} with land(self, other) {\n  { raw: self.raw & other.raw }\n}\n\n",
      )
      mbt.write_string("///|\n")
      mbt.write_string("pub extend \{en.name} with BitAnd::{land}\n\n")
      mbt.write_string("///|\n")
      mbt.write_string(
        "pub impl BitXOr for \{en.name} with lxor(self, other) {\n  { raw: self.raw ^ other.raw }\n}\n\n",
      )
      mbt.write_string("///|\n")
      mbt.write_string("pub extend \{en.name} with BitXOr::{lxor}\n\n")
      let seen_bf_fn : Map[String, Bool] = Map([])
      for
        k in [
          "from_raw", "empty", "lor", "land", "lxor", "without", "contains", "intersects",
          "is_empty", "equal", "not_equal", "hash_combine", "hash", "output", "to_string",
          "to_repr",
        ] {
        seen_bf_fn.set(k, true)
      }
      for m in en.members {
        let fn_n = to_snake_case(m.mbt_name)
        if !seen_bf_fn.contains(fn_n) {
          seen_bf_fn.set(fn_n, true)
          write_doc_comment(
            mbt,
            if m.doc.trim().is_empty() {
              "The `\{m.mbt_name}` flag of `\{en.name}`."
            } else {
              m.doc
            },
            "",
            "",
          )
          mbt.write_string(
            "pub fn \{en.name}::\{fn_n}() -> \{en.name} {\n  { raw: \{m.value}U }\n}\n\n",
          )
        }
        write_doc_comment(
          mbt,
          if m.doc.trim().is_empty() {
            "Raw bits of `\{en.name}` member `\{m.mbt_name}`."
          } else {
            m.doc
          },
          "",
          "",
        )
        mbt.write_string("pub const \{m.const_name} : UInt = \{m.value}U\n\n")
      }
      mbt.write_string("///|\n")
      mbt.write_string(
        "pub impl Eq for \{en.name} with equal(self, other) {\n  self.raw == other.raw\n}\n\n",
      )
      mbt.write_string("///|\n")
      mbt.write_string("pub extend \{en.name} with Eq::{equal, not_equal}\n\n")
      mbt.write_string("///|\n")
      mbt.write_string(
        "pub impl Hash for \{en.name} with hash_combine(self, hasher) {\n  hasher.combine(self.raw)\n}\n\n",
      )
      mbt.write_string("///|\n")
      mbt.write_string(
        "pub extend \{en.name} with Hash::{hash_combine, hash}\n\n",
      )
      mbt.write_string("///|\n")
      mbt.write_string(
        "pub impl Show for \{en.name} with output(self, logger) {\n  logger.write_string(\"\{en.name}(0x\\{self.raw.to_string(radix=16)})\")\n}\n\n",
      )
      mbt.write_string("///|\n")
      mbt.write_string(
        "pub extend \{en.name} with Show::{output, to_string}\n\n",
      )
      mbt.write_string("///|\n")
      mbt.write_string(
        "pub impl @debug.Debug for \{en.name} with to_repr(self) {\n  @debug.Repr::literal(self.to_string())\n}\n\n",
      )
      mbt.write_string("///|\n")
      mbt.write_string("pub extend \{en.name} with @debug.Debug::{to_repr}\n\n")
    } else {
      write_doc_comment(mbt, en.doc, docs_url, "")
      mbt.write_string("pub(all) enum \{en.name} {\n")
      for m in en.members {
        mbt.write_string("  \{m.mbt_name}\n")
      }
      mbt.write_string("  Unknown(Int)\n}\n\n")
      write_doc1(mbt, "The C `\{en.c_type}` value.")
      mbt.write_string(
        "pub fn \{en.name}::to_raw(self : \{en.name}) -> Int {\n  match self {\n",
      )
      for m in en.members {
        mbt.write_string("    \{m.mbt_name} => \{m.value}\n")
      }
      mbt.write_string("    Unknown(v) => v\n  }\n}\n\n")
      write_doc1(
        mbt,
        "Map a C `\{en.c_type}` value; unknown values become `Unknown(raw)`.",
      )
      mbt.write_string(
        "pub fn \{en.name}::from_raw(raw : Int) -> \{en.name} {\n  match raw {\n",
      )
      let seen_vals : Map[Int64, Bool] = Map([])
      for m in en.members {
        if !seen_vals.contains(m.value) {
          seen_vals.set(m.value, true)
          mbt.write_string("    \{m.value} => \{m.mbt_name}\n")
        }
      }
      mbt.write_string("    v => Unknown(v)\n  }\n}\n\n")
      mbt.write_string("///|\n")
      mbt.write_string(
        "pub impl Eq for \{en.name} with equal(self, other) {\n  self.to_raw() == other.to_raw()\n}\n\n",
      )
      mbt.write_string("///|\n")
      mbt.write_string("pub extend \{en.name} with Eq::{equal, not_equal}\n\n")
      mbt.write_string("///|\n")
      mbt.write_string(
        "pub impl Hash for \{en.name} with hash_combine(self, hasher) {\n  hasher.combine(self.to_raw())\n}\n\n",
      )
      mbt.write_string("///|\n")
      mbt.write_string(
        "pub extend \{en.name} with Hash::{hash_combine, hash}\n\n",
      )
      mbt.write_string("///|\n")
      mbt.write_string(
        "pub impl Show for \{en.name} with output(self, logger) {\n  let name = match self {\n",
      )
      for m in en.members {
        mbt.write_string("    \{m.mbt_name} => \"\{en.name}::\{m.mbt_name}\"\n")
      }
      mbt.write_string(
        "    Unknown(v) => \"\{en.name}::Unknown(\\{v})\"\n  }\n  logger.write_string(name)\n}\n\n",
      )
      mbt.write_string("///|\n")
      mbt.write_string(
        "pub extend \{en.name} with Show::{output, to_string}\n\n",
      )
      mbt.write_string("///|\n")
      mbt.write_string(
        "pub impl @debug.Debug for \{en.name} with to_repr(self) {\n  @debug.Repr::literal(self.to_string())\n}\n\n",
      )
      mbt.write_string("///|\n")
      mbt.write_string("pub extend \{en.name} with @debug.Debug::{to_repr}\n\n")
    }
    for f in en.functions {
      let f_url = docs_url_for(
        resolved.cfg,
        "enum_func",
        en.name,
        en.c_type,
        f.gir_name,
        f.c_identifier,
      )
      emit_callable_full(
        pkg,
        c_proto,
        c_body,
        protos,
        emitted_c_syms,
        emitted_cbs,
        mbt,
        f,
        None,
        Some(en.name),
        None,
        f_url,
      )
    }
  }

  // Boxed & fundamental records
  for rec in resolved.records {
    let docs_url = docs_url_for(
      resolved.cfg,
      if rec.is_fundamental {
        "class"
      } else {
        "struct"
      },
      rec.name,
      rec.c_type,
      "",
      "",
    )
    let member_url = fn(kind : String, c : ResolvedCallable) {
      docs_url_for(
        resolved.cfg,
        kind,
        rec.name,
        rec.c_type,
        c.gir_name,
        c.c_identifier,
      )
    }
    write_doc_comment(mbt, rec.doc, docs_url, "")
    mbt.write_string("pub struct \{rec.name}(@LinuxRuntime.BoxedHandle)\n\n")
    write_doc1(mbt, "Wrap an owned `\{rec.c_type}` handle.")
    mbt.write_string(
      "pub fn \{rec.name}::from_boxed(handle : @LinuxRuntime.BoxedHandle) -> \{rec.name} {\n  \{rec.name}(handle)\n}\n\n",
    )
    write_doc1(mbt, "The underlying `\{rec.c_type}` handle.")
    mbt.write_string(
      "pub fn \{rec.name}::as_boxed(self : \{rec.name}) -> @LinuxRuntime.BoxedHandle {\n  self.0\n}\n\n",
    )
    mbt.write_string("///|\n")
    mbt.write_string(
      "pub impl @LinuxRuntime.IsBoxed for \{rec.name} with as_boxed(self) {\n  self.0\n}\n\n",
    )
    mbt.write_string("///|\n")
    mbt.write_string(
      "pub impl Eq for \{rec.name} with equal(self, other) {\n  self.0 == other.0\n}\n\n",
    )
    mbt.write_string("///|\n")
    mbt.write_string("pub extend \{rec.name} with Eq::{equal, not_equal}\n\n")
    mbt.write_string("///|\n")
    mbt.write_string(
      "pub impl Hash for \{rec.name} with hash_combine(self, hasher) {\n  hasher.combine(self.0)\n}\n\n",
    )
    mbt.write_string("///|\n")
    mbt.write_string(
      "pub extend \{rec.name} with Hash::{hash_combine, hash}\n\n",
    )
    mbt.write_string("///|\n")
    mbt.write_string(
      "pub impl Show for \{rec.name} with output(self, logger) {\n  logger.write_string(\"\{rec.name}@0x\\{self.0.addr().to_string(radix=16)}\")\n}\n\n",
    )
    mbt.write_string("///|\n")
    mbt.write_string(
      "pub extend \{rec.name} with Show::{output, to_string}\n\n",
    )
    mbt.write_string("///|\n")
    mbt.write_string(
      "pub impl @debug.Debug for \{rec.name} with to_repr(self) {\n  @debug.Repr::literal(self.to_string())\n}\n\n",
    )
    mbt.write_string("///|\n")
    mbt.write_string("pub extend \{rec.name} with @debug.Debug::{to_repr}\n\n")

    let has_rec_gtype = !rec.get_type_fn.is_empty() &&
      rec.get_type_fn != "intern"
    if has_rec_gtype {
      let c_gt = "mbt_\{pkg.to_lower()}_\{to_snake_case(rec.name)}_get_type"
      emit_c_proto(protos, c_proto, rec.get_type_fn, "size_t", [])
      c_body.write_string(
        "MOONBIT_FFI_EXPORT uint64_t \{c_gt}(void) {\n  return (uint64_t)\{rec.get_type_fn}();\n}\n\n",
      )
      mbt.write_string("///|\n")
      mbt.write_string(
        "extern \"C\" fn c_\{rec.name}_get_type() -> UInt64 = \"\{c_gt}\"\n\n",
      )
      write_doc1(mbt, "The runtime GType of `\{rec.name}`.")
      mbt.write_string(
        "pub fn \{rec.name}::static_gtype() -> @LinuxRuntime.GType {\n  @LinuxRuntime.GType::from_raw(c_\{rec.name}_get_type())\n}\n\n",
      )
      mbt.write_string("///|\n")
      mbt.write_string(
        "pub impl @LinuxRuntime.BoxedClass for \{rec.name} with from_boxed(h) {\n  \{rec.name}(h)\n}\n\n",
      )
      mbt.write_string("///|\n")
      mbt.write_string(
        "pub impl @LinuxRuntime.BoxedClass for \{rec.name} with static_gtype() {\n  @LinuxRuntime.GType::from_raw(c_\{rec.name}_get_type())\n}\n\n",
      )
    }

    if rec.is_fundamental &&
      (rec.has_subtypes || rec.parent_fundamental is Some(_)) {
      let conv = trait_conv_name(pkg, rec.name)
      match rec.parent_fundamental {
        Some((ppkg, pname)) =>
          mbt.write_string(
            "pub(open) trait Is\{rec.name}: \{qual_pkg(pkg, ppkg)}Is\{pname} {\n  \{conv}(Self) -> \{rec.name}\n}\n\n",
          )
        None =>
          mbt.write_string(
            "pub(open) trait Is\{rec.name} {\n  \{conv}(Self) -> \{rec.name}\n}\n\n",
          )
      }
      mbt.write_string("///|\n")
      mbt.write_string(
        "pub impl Is\{rec.name} for \{rec.name} with \{conv}(self) {\n  self\n}\n\n",
      )
      mbt.write_string("///|\n")
      mbt.write_string(
        "pub extend \{rec.name} with Is\{rec.name}::{\{conv}}\n\n",
      )
      for anc in rec.ancestors {
        let (apkg, aname) = anc
        let atr = "\{qual_pkg(pkg, apkg)}Is\{aname}"
        let aconv = trait_conv_name(apkg, aname)
        mbt.write_string("///|\n")
        mbt.write_string(
          "pub impl \{atr} for \{rec.name} with \{aconv}(self) {\n  \{qual_pkg(pkg, apkg)}\{aname}::from_boxed(self.0)\n}\n\n",
        )
        mbt.write_string("///|\n")
        mbt.write_string("pub extend \{rec.name} with \{atr}::{\{aconv}}\n\n")
      }
      if has_rec_gtype {
        let (rpkg, rname) = if rec.ancestors.is_empty() {
          (pkg, rec.name)
        } else {
          rec.ancestors[rec.ancestors.length() - 1]
        }
        let rtr = "\{qual_pkg(pkg, rpkg)}Is\{rname}"
        let rconv = trait_conv_name(rpkg, rname)
        write_doc1(mbt, "Checked downcast to `\{rec.name}`.")
        mbt.write_string(
          "pub fn[S : \{rtr}] \{rec.name}::cast(obj : S) -> \{rec.name}? {\n",
        )
        mbt.write_string("  let h = obj.\{rconv}().as_boxed()\n")
        mbt.write_string(
          "  if @LinuxRuntime.boxed_is_a(h, \{rec.name}::static_gtype()) {\n",
        )
        mbt.write_string("    Some(\{rec.name}::from_boxed(h))\n")
        mbt.write_string("  } else {\n")
        mbt.write_string("    None\n  }\n}\n\n")
      }
    }

    let mut has_new_ctor = false
    for c in rec.constructors {
      if c.mbt_name == "new" {
        has_new_ctor = true
      }
    }
    for f in rec.functions {
      if f.mbt_name == "new" {
        has_new_ctor = true
      }
    }
    for m in rec.methods {
      if m.mbt_name == "new" {
        has_new_ctor = true
      }
    }

    let can_memcopy_fields = rec.copy_fn.has_prefix("__memcopy__:") &&
      rec.struct_size > 0
    let mut all_writable = !rec.fields.is_empty()
    // If plain primitive fields + (GType or memcopy layout) exist (e.g. Gdk.RGBA, Gdk.Rectangle, Pango.Rectangle, Gsk.Shadow), emit `new` and field getters/setters
    if !rec.fields.is_empty() &&
      !rec.c_type.is_empty() &&
      (has_rec_gtype || can_memcopy_fields) {
      for fld in rec.fields {
        if !fld.writable {
          all_writable = false
        }
      }
      let c_rec_ty = "mbt_\{pkg.to_lower()}_rec_\{rec.name}"
      c_body.write_string("typedef struct {\n")
      for fld in rec.fields {
        c_body.write_string("  \{c_abi_type_str(fld.ty, false)} \{fld.name};\n")
      }
      c_body.write_string("} \{c_rec_ty};\n\n")
      if has_rec_gtype {
        emit_c_proto(protos, c_proto, rec.get_type_fn, "size_t", [])
        emit_c_proto(protos, c_proto, "g_boxed_copy", "void *", [
          "size_t", "const void *",
        ])
        emit_c_proto(protos, c_proto, "g_boxed_free", "void", [
          "size_t", "void *",
        ])
      }

      if all_writable && !has_new_ctor {
        let c_new_sym = "mbt_\{pkg.to_lower()}_\{to_snake_case(rec.name)}_new_fields"
        let c_params : Array[String] = []
        let sig_params : Array[String] = []
        let ext_params : Array[String] = []
        let call_args : Array[String] = []
        for fld in rec.fields {
          let ft_c = c_ffi_type_str(fld.ty)
          c_params.push("\{ft_c} f_\{fld.name}")
          let ft_m = mbt_type_str(pkg, fld.ty, false)
          let def = match fld.ty {
            TF32 => "0.0F"
            TF64 => "0.0"
            TBool => "false"
            _ => "0"
          }
          sig_params.push("\{fld.name}? : \{ft_m} = \{def}")
          ext_params.push("f_\{fld.name} : \{ft_m}")
          call_args.push(fld.name)
        }
        let (gt_e, cfn_e, ffn_e) = boxed_copy_free_c_exprs(
          pkg,
          protos,
          c_proto,
          c_body,
          rec.get_type_fn,
          rec.copy_fn,
          rec.free_fn,
        )
        c_body.write_string(
          "MOONBIT_FFI_EXPORT void *\{c_new_sym}(\{comma(c_params)}) {\n",
        )
        c_body.write_string("  \{c_rec_ty} v;\n")
        c_body.write_string("  memset(&v, 0, sizeof(v));\n")
        for fld in rec.fields {
          c_body.write_string("  v.\{fld.name} = f_\{fld.name};\n")
        }
        if has_rec_gtype {
          c_body.write_string(
            "  void *copy = g_boxed_copy(\{rec.get_type_fn}(), &v);\n",
          )
          c_body.write_string(
            "  return linux_wrap_boxed(copy, \{gt_e}, \{cfn_e}, \{ffn_e}, 1);\n",
          )
        } else {
          c_body.write_string(
            "  void *copy = linux_boxed_alloc0(\{rec.struct_size});\n",
          )
          c_body.write_string(
            "  memcpy(copy, &v, sizeof(v) < \{rec.struct_size} ? sizeof(v) : \{rec.struct_size});\n",
          )
          c_body.write_string(
            "  return linux_wrap_boxed(copy, 0, \{cfn_e}, \{ffn_e}, 1);\n",
          )
        }
        c_body.write_string("}\n\n")
        mbt.write_string("///|\n")
        mbt.write_string(
          "extern \"C\" fn c_\{rec.name}_new_fields(\{comma(ext_params)}) -> @LinuxRuntime.BoxedHandle = \"\{c_new_sym}\"\n\n",
        )
        write_doc1(
          mbt,
          "A new `\{c_rec_ty}` from its fields (copied into a boxed value).",
        )
        mbt.write_string(
          "pub fn \{rec.name}::new(\{comma(sig_params)}) -> \{rec.name} {\n",
        )
        mbt.write_string(
          "  \{rec.name}(c_\{rec.name}_new_fields(\{comma(call_args)}))\n}\n\n",
        )
        has_new_ctor = true
      }

      for fld in rec.fields {
        let ft_c = c_ffi_type_str(fld.ty)
        let ft_m = mbt_type_str(pkg, fld.ty, false)
        let c_get = "mbt_\{pkg.to_lower()}_\{to_snake_case(rec.name)}_get_\{fld.name}"
        c_body.write_string("MOONBIT_FFI_EXPORT \{ft_c} \{c_get}(void *h) {\n")
        c_body.write_string(
          "  \{c_rec_ty} *p = (\{c_rec_ty} *)linux_unwrap_boxed(h);\n",
        )
        c_body.write_string(
          "  return p != NULL ? (\{ft_c})p->\{fld.name} : 0;\n}\n\n",
        )
        mbt.write_string("///|\n")
        mbt.write_string("#borrow(h)\n")
        mbt.write_string(
          "extern \"C\" fn c_\{rec.name}_get_\{fld.name}(h : @LinuxRuntime.BoxedHandle) -> \{ft_m} = \"\{c_get}\"\n\n",
        )
        write_doc1(mbt, "The `\{fld.name}` field of `\{c_rec_ty}`.")
        mbt.write_string(
          "pub fn \{rec.name}::\{fld.name}(self : \{rec.name}) -> \{ft_m} {\n",
        )
        mbt.write_string(
          "  let v = c_\{rec.name}_get_\{fld.name}(self.0)\n  @LinuxRuntime.keep_alive_boxed(self.0)\n  v\n}\n\n",
        )
        if fld.writable {
          let c_set = "mbt_\{pkg.to_lower()}_\{to_snake_case(rec.name)}_set_\{fld.name}"
          c_body.write_string(
            "MOONBIT_FFI_EXPORT void \{c_set}(void *h, \{ft_c} val) {\n",
          )
          c_body.write_string(
            "  \{c_rec_ty} *p = (\{c_rec_ty} *)linux_unwrap_boxed(h);\n",
          )
          c_body.write_string(
            "  if (p != NULL) { p->\{fld.name} = val; }\n}\n\n",
          )
          mbt.write_string("///|\n")
          mbt.write_string("#borrow(h)\n")
          mbt.write_string(
            "extern \"C\" fn c_\{rec.name}_set_\{fld.name}(h : @LinuxRuntime.BoxedHandle, val : \{ft_m}) -> Unit = \"\{c_set}\"\n\n",
          )
          write_doc1(mbt, "Set the `\{fld.name}` field of `\{c_rec_ty}`.")
          mbt.write_string(
            "pub fn \{rec.name}::set_\{fld.name}(self : \{rec.name}, val : \{ft_m}) -> Unit {\n",
          )
          mbt.write_string(
            "  c_\{rec.name}_set_\{fld.name}(self.0, val)\n  @LinuxRuntime.keep_alive_boxed(self.0)\n}\n\n",
          )
        }
      }
    }

    if !has_new_ctor &&
      !rec.is_fundamental &&
      !rec.c_type.is_empty() &&
      rec.struct_size > 0 &&
      !resolved.cfg.skiplist.contains("\{rec.name}::new_zero") &&
      (has_rec_gtype || rec.copy_fn.has_prefix("__memcopy__:")) {
      let c_zero_sym = "mbt_\{pkg.to_lower()}_\{to_snake_case(rec.name)}_new_zero"
      let (gt_e, cfn_e, ffn_e) = boxed_copy_free_c_exprs(
        pkg,
        protos,
        c_proto,
        c_body,
        rec.get_type_fn,
        rec.copy_fn,
        rec.free_fn,
      )
      c_body.write_string("MOONBIT_FFI_EXPORT void *\{c_zero_sym}(void) {\n")
      if has_rec_gtype {
        emit_c_proto(protos, c_proto, "g_boxed_copy", "void *", [
          "size_t", "const void *",
        ])
        c_body.write_string("  uint8_t z[\{rec.struct_size}];\n")
        c_body.write_string("  memset(z, 0, sizeof(z));\n")
        c_body.write_string(
          "  void *copy = g_boxed_copy(\{rec.get_type_fn}(), z);\n",
        )
        c_body.write_string(
          "  return linux_wrap_boxed(copy, \{gt_e}, \{cfn_e}, \{ffn_e}, 1);\n",
        )
      } else {
        c_body.write_string(
          "  void *p = linux_boxed_alloc0(\{rec.struct_size});\n",
        )
        c_body.write_string(
          "  return linux_wrap_boxed(p, 0, \{cfn_e}, \{ffn_e}, 1);\n",
        )
      }
      c_body.write_string("}\n\n")
      mbt.write_string("///|\n")
      mbt.write_string(
        "extern \"C\" fn c_\{rec.name}_new_zero() -> @LinuxRuntime.BoxedHandle = \"\{c_zero_sym}\"\n\n",
      )
      write_doc1(mbt, "Allocate a zero-initialized `\{rec.c_type}`.")
      mbt.write_string("pub fn \{rec.name}::new() -> \{rec.name} {\n")
      mbt.write_string("  \{rec.name}(c_\{rec.name}_new_zero())\n}\n\n")
    }

    let boxed_self = TBoxed(
      pkg,
      rec.name,
      rec.get_type_fn,
      rec.copy_fn,
      rec.free_fn,
    )
    for c in rec.constructors {
      emit_callable_full(
        pkg,
        c_proto,
        c_body,
        protos,
        emitted_c_syms,
        emitted_cbs,
        mbt,
        c,
        None,
        Some(rec.name),
        None,
        member_url("ctor", c),
      )
    }
    for m in rec.methods {
      emit_callable_full(
        pkg,
        c_proto,
        c_body,
        protos,
        emitted_c_syms,
        emitted_cbs,
        mbt,
        m,
        Some(boxed_self),
        Some(rec.name),
        None,
        member_url("method", m),
      )
    }
    for f in rec.functions {
      emit_callable_full(
        pkg,
        c_proto,
        c_body,
        protos,
        emitted_c_syms,
        emitted_cbs,
        mbt,
        f,
        None,
        Some(rec.name),
        None,
        member_url("type_func", f),
      )
    }
  }

  // GObject Classes & Interfaces
  for cl in resolved.classes {
    let kind_slug = if cl.is_interface { "iface" } else { "class" }
    let docs_url = docs_url_for(
      resolved.cfg,
      kind_slug,
      cl.name,
      cl.c_type,
      "",
      "",
    )
    let member_url = fn(kind : String, mem : String, c_id : String) {
      docs_url_for(resolved.cfg, kind, cl.name, cl.c_type, mem, c_id)
    }
    write_doc_comment(mbt, cl.doc, docs_url, "")
    mbt.write_string("pub struct \{cl.name}(@LinuxRuntime.GObjectHandle)\n\n")

    let has_get_type = !cl.get_type_fn.is_empty() && cl.get_type_fn != "intern"
    if has_get_type {
      let c_gt = c_stub_sym(pkg, cl.get_type_fn)
      emit_c_proto(protos, c_proto, cl.get_type_fn, "size_t", [])
      c_body.write_string(
        "MOONBIT_FFI_EXPORT uint64_t \{c_gt}(void) {\n  return (uint64_t)\{cl.get_type_fn}();\n}\n\n",
      )
      mbt.write_string("///|\n")
      mbt.write_string(
        "extern \"C\" fn c_\{cl.name}_get_type() -> UInt64 = \"\{c_gt}\"\n\n",
      )
    }

    // Trait Is<Class> (supertrait is parent trait or @LinuxRuntime.IsGObject)
    let super_trait = if !cl.is_interface && !cl.ancestors.is_empty() {
      let (ppkg, pname) = cl.ancestors[0]
      "\{qual_pkg(pkg, ppkg)}Is\{pname}"
    } else {
      "@LinuxRuntime.IsGObject"
    }
    let conv = trait_conv_name(pkg, cl.name)
    write_doc1(
      mbt,
      "Methods of `\{cl.name}`, available on it and every subtype; `\{conv}` upcasts.",
    )
    mbt.write_string("pub(open) trait Is\{cl.name}: \{super_trait} {\n")
    mbt.write_string("  \{conv}(Self) -> \{cl.name}\n")
    for m in cl.methods {
      let styles = param_styles(m.mbt_name, m.params, m.cb_param is Some(_))
      let tparams : Array[String] = ["Self"]
      for i in 0..<m.params.length() {
        let p = m.params[i]
        let ty_s = pub_type_str(pkg, p.ty, true, true)
        if styles[i] == 2 {
          tparams.push("\{p.name}? : \{ty_s}")
        } else if p.nullable {
          tparams.push("\{ty_s}?")
        } else {
          tparams.push(ty_s)
        }
      }
      match m.cb_param {
        Some(cb) => {
          let cb_s = callback_mbt_sig(pkg, cb)
          tparams.push(
            if cb.nullable && m.params.is_empty() {
              "(\{cb_s})?"
            } else if cb.nullable {
              "\{cb.mbt_name}? : \{cb_s}"
            } else {
              cb_s
            },
          )
        }
        None => ()
      }
      let ret_f = callable_ret_mbt_str(pkg, m)
      let raise_s = if m.throws { " raise @LinuxRuntime.GError" } else { "" }
      write_doc_lines(
        mbt,
        m.doc,
        member_url("method", m.gir_name, m.c_identifier),
        "  ",
      )
      mbt.write_string(
        "  \{m.mbt_name}(\{comma(tparams)}) -> \{ret_f}\{raise_s} = _\n",
      )
    }
    for am in cl.async_methods {
      let styles = param_styles(am.mbt_name, am.params, false)
      let tparams : Array[String] = ["Self"]
      for i in 0..<am.params.length() {
        let p = am.params[i]
        let ty_s = pub_type_str(pkg, p.ty, true, true)
        if styles[i] == 2 {
          tparams.push("\{p.name}? : \{ty_s}")
        } else if p.nullable {
          tparams.push("\{ty_s}?")
        } else {
          tparams.push(ty_s)
        }
      }
      let ret_b = pub_type_str(pkg, am.ret_ty, false, true)
      let ret_f = if am.ret_nullable { "\{ret_b}?" } else { ret_b }
      let raise_s = if am.throws { " raise @LinuxRuntime.GError" } else { "" }
      let am_gir = if am.mbt_name.has_suffix("_") {
        am.mbt_name[:am.mbt_name.length() - 1].to_owned()
      } else {
        am.mbt_name
      }
      write_doc_lines(
        mbt,
        am.doc,
        member_url("method", am_gir, am.start_c_id),
        "  ",
      )
      mbt.write_string(
        "  async \{am.mbt_name}(\{comma(tparams)}) -> \{ret_f}\{raise_s} = _\n",
      )
    }
    for s in cl.signals {
      let cb_ps : Array[String] = [cl.name]
      for p in s.params {
        let pt = mbt_type_str(pkg, p.ty, false)
        cb_ps.push(if p.nullable { "\{pt}?" } else { pt })
      }
      let cb_ret = signal_ret_mbt_str(pkg, s.ret_ty)
      let cb_ty = "(\{comma(cb_ps)}) -> \{cb_ret}"
      write_doc_lines(mbt, s.doc, member_url("signal", s.gir_name, ""), "  ")
      if s.detailed {
        mbt.write_string(
          "  \{s.mbt_name}(Self, \{cb_ty}, detail? : String, after? : Bool) -> @LinuxRuntime.SignalHandlerId = _\n",
        )
      } else {
        mbt.write_string(
          "  \{s.mbt_name}(Self, \{cb_ty}, after? : Bool) -> @LinuxRuntime.SignalHandlerId = _\n",
        )
      }
    }
    mbt.write_string("}\n\n")

    // Default impls on Is<Class>
    let self_go = TGObject(pkg, cl.name)
    for m in cl.methods {
      emit_callable_full(
        pkg,
        c_proto,
        c_body,
        protos,
        emitted_c_syms,
        emitted_cbs,
        mbt,
        m,
        Some(self_go),
        None,
        Some((pkg, cl.name)),
        "",
      )
    }
    for am in cl.async_methods {
      emit_async_method(
        pkg,
        c_proto,
        c_body,
        protos,
        emitted_c_syms,
        emitted_fin_ext,
        mbt,
        am,
        cl.name,
      )
    }
    for s in cl.signals {
      let (skey, c_conn) = emit_signal_trampoline_c(
        pkg, c_proto, c_body, protos, emitted_sigs, s,
      )
      emit_signal_mbt(pkg, mbt, emitted_sig_ext, s, c_conn, skey, cl.name)
    }

    // Inherent constructors & static functions
    for c in cl.constructors {
      emit_callable_full(
        pkg,
        c_proto,
        c_body,
        protos,
        emitted_c_syms,
        emitted_cbs,
        mbt,
        c,
        None,
        Some(cl.name),
        None,
        member_url("ctor", c.gir_name, c.c_identifier),
      )
    }
    for f in cl.functions {
      emit_callable_full(
        pkg,
        c_proto,
        c_body,
        protos,
        emitted_c_syms,
        emitted_cbs,
        mbt,
        f,
        None,
        Some(cl.name),
        None,
        member_url("type_func", f.gir_name, f.c_identifier),
      )
    }

    // Core trait impls + pub extend (collision-free across ancestor/interface hierarchy)
    let mut has_tap = false
    for m in cl.methods {
      if m.mbt_name == "tap" {
        has_tap = true
      }
    }
    for am in cl.async_methods {
      if am.mbt_name == "tap" {
        has_tap = true
      }
    }
    for c in cl.constructors {
      if c.mbt_name == "tap" {
        has_tap = true
      }
    }
    for f in cl.functions {
      if f.mbt_name == "tap" {
        has_tap = true
      }
    }
    for s in cl.signals {
      if s.mbt_name == "tap" {
        has_tap = true
      }
    }
    for anc in cl.ancestors {
      match trait_methods.get("\{anc.0}.\{anc.1}") {
        Some(names) =>
          for mn in names {
            if mn == "tap" {
              has_tap = true
            }
          }
        None => ()
      }
    }
    for ifc in cl.interfaces {
      match trait_methods.get("\{ifc.0}.\{ifc.1}") {
        Some(names) =>
          for mn in names {
            if mn == "tap" {
              has_tap = true
            }
          }
        None => ()
      }
    }
    mbt.write_string("///|\n")
    mbt.write_string(
      "pub impl @LinuxRuntime.IsGObject for \{cl.name} with as_gobject(self) {\n  self.0\n}\n\n",
    )
    mbt.write_string("///|\n")
    mbt.write_string(
      "pub extend \{cl.name} with @LinuxRuntime.IsGObject::{as_gobject, type_name, is_a, ref_count, is_floating, addr}\n\n",
    )
    if !has_tap {
      mbt.write_string("///|\n")
      mbt.write_string(
        "/// Run `f(self)` for side effects and return `self` for fluent chaining.\n",
      )
      mbt.write_string(
        "pub fn \{cl.name}::tap(self : \{cl.name}, f : (\{cl.name}) -> Unit raise?) -> \{cl.name} raise? {\n  f(self)\n  self\n}\n\n",
      )
    }
    mbt.write_string("///|\n")
    mbt.write_string(
      "pub impl @LinuxRuntime.GObjectClass for \{cl.name} with from_gobject(h) {\n  \{cl.name}(h)\n}\n\n",
    )
    mbt.write_string("///|\n")
    if has_get_type {
      mbt.write_string(
        "pub impl @LinuxRuntime.GObjectClass for \{cl.name} with static_gtype() {\n  @LinuxRuntime.GType::from_raw(c_\{cl.name}_get_type())\n}\n\n",
      )
    } else {
      mbt.write_string(
        "pub impl @LinuxRuntime.GObjectClass for \{cl.name} with static_gtype() {\n  @LinuxRuntime.GType::invalid()\n}\n\n",
      )
    }
    mbt.write_string("///|\n")
    mbt.write_string(
      "pub extend \{cl.name} with @LinuxRuntime.GObjectClass::{from_gobject, static_gtype}\n\n",
    )
    mbt.write_string("///|\n")
    mbt.write_string(
      "/// Checked downcast: `Some` when the runtime type of `obj` is `\{cl.name}` or a subtype (implements it, for interfaces).\n",
    )
    mbt.write_string(
      "pub fn[S : @LinuxRuntime.IsGObject] \{cl.name}::cast(obj : S) -> \{cl.name}? {\n  @LinuxRuntime.cast(obj)\n}\n\n",
    )
    mbt.write_string("///|\n")
    mbt.write_string(
      "pub impl Eq for \{cl.name} with equal(self, other) {\n  self.0 == other.0\n}\n\n",
    )
    mbt.write_string("///|\n")
    mbt.write_string("pub extend \{cl.name} with Eq::{equal, not_equal}\n\n")
    mbt.write_string("///|\n")
    mbt.write_string(
      "pub impl Hash for \{cl.name} with hash_combine(self, hasher) {\n  hasher.combine(self.0)\n}\n\n",
    )
    mbt.write_string("///|\n")
    mbt.write_string(
      "pub extend \{cl.name} with Hash::{hash_combine, hash}\n\n",
    )
    mbt.write_string("///|\n")
    mbt.write_string(
      "pub impl Show for \{cl.name} with output(self, logger) {\n  logger.write_string(self.0.to_string())\n}\n\n",
    )
    mbt.write_string("///|\n")
    mbt.write_string("pub extend \{cl.name} with Show::{output, to_string}\n\n")
    mbt.write_string("///|\n")
    mbt.write_string(
      "pub impl @debug.Debug for \{cl.name} with to_repr(self) {\n  @debug.Repr::literal(self.to_string())\n}\n\n",
    )
    mbt.write_string("///|\n")
    mbt.write_string("pub extend \{cl.name} with @debug.Debug::{to_repr}\n\n")

    // Own Is<Class> impl & extend + ancestors + interfaces
    let promoted : Map[String, Bool] = Map([])
    for
      r in [
        "as_gobject", "from_gobject", "static_gtype", "cast", "type_name", "is_a",
        "ref_count", "is_floating", "addr", "equal", "not_equal", "hash_combine",
        "hash", "output", "to_string", "to_repr",
      ] {
      promoted.set(r, true)
    }
    if !has_tap {
      promoted.set("tap", true)
    }
    for c in cl.constructors {
      promoted.set(c.mbt_name, true)
    }
    for f in cl.functions {
      promoted.set(f.mbt_name, true)
    }

    // Own trait first
    mbt.write_string("///|\n")
    mbt.write_string(
      "pub impl Is\{cl.name} for \{cl.name} with \{conv}(self) {\n  self\n}\n\n",
    )
    let own_ext : Array[String] = []
    match trait_methods.get("\{pkg}.\{cl.name}") {
      Some(names) =>
        for mn in names {
          if !promoted.contains(mn) {
            promoted.set(mn, true)
            own_ext.push(mn)
          }
        }
      None => own_ext.push(conv)
    }
    if !own_ext.is_empty() {
      mbt.write_string("///|\n")
      mbt.write_string(
        "pub extend \{cl.name} with Is\{cl.name}::{\{comma(own_ext)}}\n\n",
      )
    }

    // Ancestor classes nearest -> root
    for anc in cl.ancestors {
      let (apkg, aname) = anc
      let tr = "\{qual_pkg(pkg, apkg)}Is\{aname}"
      let aconv = trait_conv_name(apkg, aname)
      let afrom = "\{qual_pkg(pkg, apkg)}\{aname}::from_gobject(self.0)"
      mbt.write_string("///|\n")
      mbt.write_string(
        "pub impl \{tr} for \{cl.name} with \{aconv}(self) {\n  \{afrom}\n}\n\n",
      )
      let exts : Array[String] = []
      let anc_sigs : Map[String, (ResolvedSignal, String)] = Map([])
      match trait_signals.get("\{apkg}.\{aname}") {
        Some(ss) =>
          for s in ss {
            anc_sigs.set(s.0.mbt_name, s)
          }
        None => ()
      }
      match trait_methods.get("\{apkg}.\{aname}") {
        Some(names) =>
          for mn in names {
            if !promoted.contains(mn) {
              promoted.set(mn, true)
              match anc_sigs.get(mn) {
                Some((s, url)) =>
                  if !emit_typed_sender_connector(
                      resolved.cfg,
                      mbt,
                      cl.name,
                      apkg,
                      aname,
                      s,
                      url,
                      extra_imports,
                    ) {
                    exts.push(mn)
                  }
                None => exts.push(mn)
              }
            }
          }
        None => ()
      }
      if !exts.is_empty() {
        mbt.write_string("///|\n")
        mbt.write_string(
          "pub extend \{cl.name} with \{tr}::{\{comma(exts)}}\n\n",
        )
      }
    }

    // Implemented interfaces (sorted)
    for ifc in cl.interfaces {
      let (ipkg, iname) = ifc
      let tr = "\{qual_pkg(pkg, ipkg)}Is\{iname}"
      let iconv = trait_conv_name(ipkg, iname)
      let ifrom = "\{qual_pkg(pkg, ipkg)}\{iname}::from_gobject(self.0)"
      mbt.write_string("///|\n")
      mbt.write_string(
        "pub impl \{tr} for \{cl.name} with \{iconv}(self) {\n  \{ifrom}\n}\n\n",
      )
      let exts : Array[String] = []
      let if_sigs : Map[String, (ResolvedSignal, String)] = Map([])
      match trait_signals.get("\{ipkg}.\{iname}") {
        Some(ss) =>
          for s in ss {
            if_sigs.set(s.0.mbt_name, s)
          }
        None => ()
      }
      match trait_methods.get("\{ipkg}.\{iname}") {
        Some(names) =>
          for mn in names {
            if !promoted.contains(mn) {
              promoted.set(mn, true)
              match if_sigs.get(mn) {
                Some((s, url)) =>
                  if !emit_typed_sender_connector(
                      resolved.cfg,
                      mbt,
                      cl.name,
                      ipkg,
                      iname,
                      s,
                      url,
                      extra_imports,
                    ) {
                    exts.push(mn)
                  }
                None => exts.push(mn)
              }
            }
          }
        None => ()
      }
      if !exts.is_empty() {
        mbt.write_string("///|\n")
        mbt.write_string(
          "pub extend \{cl.name} with \{tr}::{\{comma(exts)}}\n\n",
        )
      }
    }
  }

  // Top-level package functions
  for f in resolved.functions {
    let docs_url = docs_url_for(
      resolved.cfg,
      "func",
      "",
      "",
      f.gir_name,
      f.c_identifier,
    )
    emit_callable_full(
      pkg,
      c_proto,
      c_body,
      protos,
      emitted_c_syms,
      emitted_cbs,
      mbt,
      f,
      None,
      None,
      None,
      docs_url,
    )
  }

  let all_skips : Array[String] = []
  for sk in resolved.skips {
    all_skips.push(sk)
  }
  for cl in resolved.classes {
    for sk in cl.skips {
      all_skips.push(sk)
    }
  }
  for rec in resolved.records {
    for sk in rec.skips {
      all_skips.push(sk)
    }
  }
  for en in resolved.enums {
    for sk in en.skips {
      all_skips.push(sk)
    }
  }
  if !all_skips.is_empty() {
    mbt.write_string("// Skipped GIR items (\{all_skips.length()} total):\n")
    for sk in all_skips {
      mbt.write_string("// skip \{sk}\n")
    }
  }

  let full_c = StringBuilder()
  full_c.write_string(c_proto.to_string())
  full_c.write_char('\n')
  full_c.write_string(c_body.to_string())
  (full_c.to_string(), mbt.to_string())
}

///|
/// Emit `generated/<Pkg>/link.json`.
pub fn emit_link_json(cfg : TranslationConfig) -> String {
  if !cfg.lazy_dlopen.is_empty() {
    return "{\n  \"package\": \"\{cfg.pkg}\",\n  \"pkg_config\": [],\n  \"lazy_soname\": \"\{cfg.lazy_dlopen}\"\n}\n"
  }
  let pcs : Array[String] = []
  for p in cfg.pkg_config {
    pcs.push("\"\{p}\"")
  }
  "{\n  \"package\": \"\{cfg.pkg}\",\n  \"pkg_config\": [\{comma(pcs)}],\n  \"soname\": \"\{cfg.soname}\"\n}\n"
}

///|
/// Emit `<Pkg>/moon.pkg` with sorted imports (`LinuxRuntime`, `core/debug`, and
/// every resolved cross-package dependency).
pub fn emit_moon_pkg(
  mod_name : String,
  cfg : TranslationConfig,
  imports : Array[String],
) -> String {
  let all_imps : Array[String] = [
    "moonbitlang/core/debug",
    "\{mod_name}/LinuxRuntime",
  ]
  for imp in imports {
    let full = "\{mod_name}/\{imp}"
    if !all_imps.contains(full) {
      all_imps.push(full)
    }
  }
  for imp in cfg.extra_imports {
    if !all_imps.contains(imp) {
      all_imps.push(imp)
    }
  }
  all_imps.sort()
  let buf = StringBuilder()
  buf.write_string(
    "// Generated package manifest (`LinuxTools`). Do not add link flags here;\n",
  )
  buf.write_string(
    "// `scripts/prebuild.mbtx` reads `generated/\{cfg.pkg}/link.json`.\n\n",
  )
  buf.write_string("import {\n")
  for p in all_imps {
    buf.write_string("  \"\{p}\",\n")
  }
  buf.write_string(
    "}\n\npkgtype(kind: \"library\")\n\nsupported_targets = \"native\"\n\n",
  )
  let stubs : Array[String] = ["\"\{cfg.stem}.generated.c\""]
  for s in cfg.extra_stubs {
    stubs.push("\"\{s}\"")
  }
  buf.write_string("options(\n")
  if cfg.allow_experimental_packages {
    buf.write_string("  \"allow-experimental-packages\": true,\n")
  }
  buf.write_string(
    "  \"native-stub\": [ \{comma(stubs)} ],\n  \"link\": { \"native\": { \"stub-cc-flags\": \"-O2 -DNDEBUG -ffunction-sections -fdata-sections\" } },\n)\n",
  )
  buf.to_string()
}
