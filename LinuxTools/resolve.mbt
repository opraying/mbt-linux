///|
/// Multi-namespace GIR resolver: loads the target `.gir` and its transitive
/// `<include>`s, filters by `max_version`, classifies every type, and resolves
/// class parent/interface closures and enum/boxed/value mappings.

///|
pub(all) enum MbtTypeKind {
  TUnit
  TBool
  TI8
  TI16
  TI32
  TI64
  TU8
  TU16
  TU32
  TU64
  TF32
  TF64
  TGType
  TSignalHandlerId
  TString(Bool) // true = filename (same UTF-8 marshaling on Linux)
  TStrv // NULL-terminated UTF-8 char** <-> Array[String]
  TBytes // (ptr, len) binary buffer <-> MoonBit Bytes
  TArray(MbtTypeKind, Int32?, Int32) // (elem_ty, fixed_size, elem_struct_size) -> Array[T] (in)
  TMutByteBuf // writable guint8* buffer without length param -> FixedArray[Byte]
  TRetArray(MbtTypeKind, Int32, String) // (elem_ty, len_c_pos, transfer) -> Array[T] (return)
  TGList(Bool, MbtTypeKind) // (is_slist, elem_ty) -> Array[T] (return only)
  TGObject(String, String) // (pkg, name)
  TBoxed(String, String, String, String, String) // (pkg, name, get_type_fn, copy_fn, free_fn)
  TEnum(String, String) // (pkg, name)
  TBitfield(String, String) // (pkg, name)
}

///|
pub struct ResolvedParam {
  name : String
  ty : MbtTypeKind
  nullable : Bool
  transfer : String
  c_type : String
  c_pos : Int32
  bytes_len_pos : Int32?
  bytes_len_ty : MbtTypeKind
}

///|
pub struct ResolvedCallbackParam {
  mbt_name : String
  scope : String // "notified" | "call"
  nullable : Bool
  cb_c_pos : Int32
  userdata_c_pos : Int32
  destroy_c_pos : Int32?
  params : Array[ResolvedParam]
  ret_ty : MbtTypeKind
}

///|
pub(all) enum OutParamKind {
  OutScalar(ResolvedParam)
  OutPtr(ResolvedParam)
  OutStruct(ResolvedParam, String, Int32)
}

///|
pub struct ResolvedCallable {
  kind : String // "constructor" | "method" | "function"
  gir_name : String
  mbt_name : String
  c_identifier : String
  doc : String
  throws : Bool
  nogil : Bool
  self_transfer_full : Bool
  self_copy_fn : String
  c_arity : Int32
  out_params : Array[OutParamKind]
  cb_param : ResolvedCallbackParam?
  raw_ret_ty : MbtTypeKind
  params : Array[ResolvedParam]
  ret_ty : MbtTypeKind
  ret_nullable : Bool
  ret_transfer : String
  ret_c_type : String
}

///|
pub struct ResolvedAsyncMethod {
  mbt_name : String
  start_c_id : String
  finish_c_id : String
  doc : String
  throws : Bool
  finish_extra_nulls : Int32
  c_arity : Int32
  cb_c_pos : Int32
  userdata_c_pos : Int32
  cancellable_idx : Int32?
  params : Array[ResolvedParam]
  ret_ty : MbtTypeKind
  ret_nullable : Bool
  ret_transfer : String
}

///|
pub struct ResolvedSignal {
  gir_name : String
  mbt_name : String
  doc : String
  detailed : Bool
  params : Array[ResolvedParam]
  ret_ty : MbtTypeKind
}

///|
pub struct ResolvedClass {
  pkg : String
  name : String
  c_type : String
  get_type_fn : String
  is_interface : Bool
  is_abstract : Bool
  doc : String
  ancestors : Array[(String, String)] // (pkg, name) nearest -> root
  interfaces : Array[(String, String)] // (pkg, name) sorted
  constructors : Array[ResolvedCallable]
  methods : Array[ResolvedCallable]
  async_methods : Array[ResolvedAsyncMethod]
  functions : Array[ResolvedCallable]
  signals : Array[ResolvedSignal]
  skips : Array[String]
}

///|
pub struct ResolvedRecordField {
  name : String
  ty : MbtTypeKind
  c_type : String
  writable : Bool
}

///|
pub struct ResolvedRecord {
  pkg : String
  name : String
  c_type : String
  get_type_fn : String
  copy_fn : String
  free_fn : String
  is_fundamental : Bool
  struct_size : Int32
  parent_fundamental : (String, String)?
  ancestors : Array[(String, String)]
  has_subtypes : Bool
  doc : String
  fields : Array[ResolvedRecordField]
  constructors : Array[ResolvedCallable]
  methods : Array[ResolvedCallable]
  functions : Array[ResolvedCallable]
  skips : Array[String]
}

///|
pub struct ResolvedEnumMember {
  mbt_name : String
  const_name : String
  value : Int64
  c_identifier : String
  doc : String
}

///|
pub struct ResolvedEnum {
  pkg : String
  name : String
  c_type : String
  is_bitfield : Bool
  doc : String
  members : Array[ResolvedEnumMember]
  functions : Array[ResolvedCallable]
  skips : Array[String]
}

///|
pub struct ResolvedConstant {
  mbt_name : String
  ty : MbtTypeKind
  raw_value : String
  doc : String
}

///|
pub struct ResolvedPackage {
  cfg : TranslationConfig
  ns_name : String
  imports : Array[String]
  classes : Array[ResolvedClass]
  records : Array[ResolvedRecord]
  enums : Array[ResolvedEnum]
  constants : Array[ResolvedConstant]
  functions : Array[ResolvedCallable]
  skips : Array[String]
}

///|
pub struct GirWorld {
  configs : Map[String, TranslationConfig]
  ns_to_pkg : Map[String, String]
  pkg_to_ns : Map[String, String]
  namespaces : Map[String, GirNamespace] // keyed by GIR namespace name
  // Fast lookup maps per GIR namespace
  aliases : Map[String, Map[String, GirTypeRef]]
  classes : Map[String, Map[String, GirClass]]
  interfaces : Map[String, Map[String, GirInterface]]
  records : Map[String, Map[String, GirRecord]]
  enums : Map[String, Map[String, GirEnum]]
  callbacks : Map[String, Map[String, GirCallable]]
}

///|
pub fn parse_ver_pair(v : String) -> (Int32, Int32) {
  if v.is_empty() {
    return (0, 0)
  }
  let parts = v.split(".").to_array()
  let maj = if parts.length() >= 1 {
    parse_dec_int(parts[0].to_owned())
  } else {
    0
  }
  let min = if parts.length() >= 2 {
    parse_dec_int(parts[1].to_owned())
  } else {
    0
  }
  (maj, min)
}

///|
fn parse_dec_int(s : String) -> Int32 {
  let t = s.trim()
  let mut acc = 0
  for ch in t {
    let c = ch.to_int()
    if c < 48 || c > 57 {
      break
    }
    acc = acc * 10 + (c - 48)
  }
  acc
}

///|
pub fn parse_int64_str(s : String) -> Int64? {
  let t = s.trim()
  if t.is_empty() {
    return None
  }
  let neg = t.has_prefix("-")
  let i = if neg || t.has_prefix("+") { 1 } else { 0 }
  if i >= t.length() {
    return None
  }
  let (base, start) = if t[i:].has_prefix("0x") || t[i:].has_prefix("0X") {
    (16, i + 2)
  } else {
    (10, i)
  }
  if start >= t.length() {
    return None
  }
  let mut acc : UInt64 = 0UL
  let ubase = base.to_uint64()
  let limit : UInt64 = if neg {
    9223372036854775808UL
  } else {
    9223372036854775807UL
  }
  for i = start; i < t.length(); i = i + 1 {
    let c = t.code_unit_at(i).to_int().unsafe_to_char()
    let d = if c is ('0'..<='9') {
      c.to_int() - '0'.to_int()
    } else if base == 16 && c is ('a'..<='f') {
      c.to_int() - 'a'.to_int() + 10
    } else if base == 16 && c is ('A'..<='F') {
      c.to_int() - 'A'.to_int() + 10
    } else {
      return None
    }
    let ud = d.to_uint64()
    if acc > (limit - ud) / ubase {
      return None
    }
    acc = acc * ubase + ud
  }
  if neg {
    if acc == 9223372036854775808UL {
      Some(-9223372036854775808L)
    } else {
      Some(-acc.reinterpret_as_int64())
    }
  } else {
    Some(acc.reinterpret_as_int64())
  }
}

///|
pub fn version_allowed(ver : String, max_ver : String) -> Bool {
  if ver.is_empty() || max_ver.is_empty() {
    return true
  }
  let (a1, a2) = parse_ver_pair(ver)
  let (b1, b2) = parse_ver_pair(max_ver)
  a1 < b1 || (a1 == b1 && a2 <= b2)
}

///|
/// Known GIR namespace -> MoonBit package mapping (overridden by config `gir`).
fn default_ns_pkg(ns : String) -> String {
  if ns == "cairo" {
    "Cairo"
  } else if ns == "freetype2" {
    "Freetype2"
  } else {
    ns
  }
}

///|
pub fn build_world(
  configs : Array[TranslationConfig],
) -> Result[GirWorld, String] {
  let cfg_map : Map[String, TranslationConfig] = Map([])
  let ns_to_pkg : Map[String, String] = Map([])
  let pkg_to_ns : Map[String, String] = Map([])
  let namespaces : Map[String, GirNamespace] = Map([])
  let aliases : Map[String, Map[String, GirTypeRef]] = Map([])
  let classes : Map[String, Map[String, GirClass]] = Map([])
  let interfaces : Map[String, Map[String, GirInterface]] = Map([])
  let records : Map[String, Map[String, GirRecord]] = Map([])
  let enums : Map[String, Map[String, GirEnum]] = Map([])
  let callbacks : Map[String, Map[String, GirCallable]] = Map([])

  for cfg in configs {
    cfg_map.set(cfg.pkg, cfg)
  }

  fn load_gir_file(path : String, pkg_hint : String) -> Result[Unit, String] {
    if !file_exists(path) {
      return Err("missing GIR file: \{path}")
    }
    let raw = read_bytes(path)
    let root = match parse_xml(raw) {
      Ok(r) => r
      Err(e) => return Err("\{path}: \{e}")
    }
    let ns = match parse_gir(root) {
      Ok(n) => n
      Err(e) => return Err("\{path}: \{e}")
    }
    let pkg = if pkg_hint.is_empty() {
      match ns_to_pkg.get(ns.name) {
        Some(p) => p
        None => default_ns_pkg(ns.name)
      }
    } else {
      pkg_hint
    }
    ns_to_pkg.set(ns.name, pkg)
    pkg_to_ns.set(pkg, ns.name)
    if !namespaces.contains(ns.name) {
      namespaces.set(ns.name, ns)
      let am : Map[String, GirTypeRef] = Map([])
      for a in ns.aliases {
        am.set(a.name, a.target)
      }
      aliases.set(ns.name, am)
      let cm : Map[String, GirClass] = Map([])
      for cl in ns.classes {
        cm.set(cl.name, cl)
      }
      classes.set(ns.name, cm)
      let im : Map[String, GirInterface] = Map([])
      for iface in ns.interfaces {
        im.set(iface.name, iface)
      }
      interfaces.set(ns.name, im)
      let rm : Map[String, GirRecord] = Map([])
      for r in ns.records {
        rm.set(r.name, r)
      }
      records.set(ns.name, rm)
      let em : Map[String, GirEnum] = Map([])
      for e in ns.enums {
        em.set(e.name, e)
      }
      enums.set(ns.name, em)
      let cbm : Map[String, GirCallable] = Map([])
      for cb in ns.callbacks {
        cbm.set(cb.name, cb)
      }
      callbacks.set(ns.name, cbm)
    }
    Ok(())
  }

  for cfg in configs {
    if !cfg.gir.is_empty() {
      match load_gir_file(cfg.gir, cfg.pkg) {
        Ok(_) => ()
        Err(e) => return Err(e)
      }
    }
  }
  // Load any <include> GIR files referenced by configured GIRs (like HarfBuzz / freetype2)
  let pending : Array[(String, String)] = []
  for _, ns in namespaces {
    for inc in ns.includes {
      if !namespaces.contains(inc.name) {
        pending.push((inc.name, inc.version))
      }
    }
  }
  while pending.length() > 0 {
    let (name, ver) = pending.pop().unwrap()
    if namespaces.contains(name) {
      continue
    }
    let path = "metadata/gir/\{name}-\{ver}.gir"
    if file_exists(path) {
      match load_gir_file(path, "") {
        Ok(_) =>
          match namespaces.get(name) {
            Some(ns) =>
              for inc in ns.includes {
                if !namespaces.contains(inc.name) {
                  pending.push((inc.name, inc.version))
                }
              }
            None => ()
          }
        Err(e) => return Err(e)
      }
    }
  }

  Ok({
    configs: cfg_map,
    ns_to_pkg,
    pkg_to_ns,
    namespaces,
    aliases,
    classes,
    interfaces,
    records,
    enums,
    callbacks,
  })
}

///|
fn split_qname(cur_ns : String, qname : String) -> (String, String) {
  match qname.split_once(".") {
    Some((ns, name)) => (ns.to_owned(), name.to_owned())
    None => (cur_ns, qname)
  }
}

///|
fn GirWorld::pkg_for_ns(self : GirWorld, ns : String) -> String {
  match self.ns_to_pkg.get(ns) {
    Some(p) => p
    None => default_ns_pkg(ns)
  }
}

///|
fn GirWorld::max_ver_for_ns(self : GirWorld, ns : String) -> String {
  let pkg = self.pkg_for_ns(ns)
  match self.configs.get(pkg) {
    Some(cfg) => cfg.max_version
    None => ""
  }
}

///|
fn GirWorld::skip_deprecated_for(
  self : GirWorld,
  ns : String,
  name : String,
) -> Bool {
  let pkg = self.pkg_for_ns(ns)
  match self.configs.get(pkg) {
    Some(cfg) =>
      cfg.skip_deprecated &&
      !cfg.allowlist.contains(name) &&
      !cfg.keep.contains(name)
    None => false
  }
}

///|
/// True if `GirClass` in `ns` descends from `GObject.Object` (and is not a
/// non-GObject fundamental like `GdkEvent` or `GskRenderNode`).
fn GirWorld::is_gobject_class(
  self : GirWorld,
  start_ns : String,
  start_name : String,
) -> Bool {
  let mut ns = start_ns
  let mut name = start_name
  let mut steps = 0
  while steps < 32 {
    if ns == "GObject" && name == "Object" {
      return true
    }
    match self.classes.get(ns) {
      Some(m) =>
        match m.get(name) {
          Some(cl) => {
            if cl.fundamental && !(ns == "GObject" && name == "Object") {
              return false
            }
            if cl.parent.is_empty() {
              return false
            }
            let (pns, pname) = split_qname(ns, cl.parent)
            ns = pns
            name = pname
            steps += 1
          }
          None => return false
        }
      None => return false
    }
  }
  false
}

///|
/// Find `glib:ref-func` / `glib:unref-func` on a fundamental class or its ancestors.
fn GirWorld::fundamental_ref_unref(
  self : GirWorld,
  start_ns : String,
  start_name : String,
) -> (String, String, String) {
  let mut ns = start_ns
  let mut name = start_name
  let mut get_type_fn = ""
  let mut ref_fn = ""
  let mut unref_fn = ""
  let mut steps = 0
  while steps < 32 {
    match self.classes.get(ns) {
      Some(m) =>
        match m.get(name) {
          Some(cl) => {
            if get_type_fn.is_empty() &&
              !cl.glib_get_type.is_empty() &&
              cl.glib_get_type != "intern" {
              get_type_fn = cl.glib_get_type
            }
            if ref_fn.is_empty() && !cl.glib_ref_func.is_empty() {
              ref_fn = cl.glib_ref_func
            }
            if unref_fn.is_empty() && !cl.glib_unref_func.is_empty() {
              unref_fn = cl.glib_unref_func
            }
            if cl.parent.is_empty() {
              break
            }
            let (pns, pname) = split_qname(ns, cl.parent)
            ns = pns
            name = pname
            steps += 1
          }
          None => break
        }
      None => break
    }
  }
  (get_type_fn, ref_fn, unref_fn)
}

///|
fn align_up(off : Int32, align : Int32) -> Int32 {
  if align <= 1 {
    off
  } else {
    (off + align - 1) / align * align
  }
}

///|
fn field_type_c_layout(
  world : GirWorld,
  cur_ns : String,
  tref : GirTypeRef,
  depth : Int32,
) -> (Int32, Int32)? {
  if depth > 12 {
    return None
  }
  if tref.is_array {
    match tref.fixed_size {
      Some(fs) if fs > 0 =>
        match tref.elem {
          Some(el) =>
            match field_type_c_layout(world, cur_ns, el, depth + 1) {
              Some((sz, al)) => return Some((sz * fs, al))
              None => return None
            }
          None => return None
        }
      _ => return Some((8, 8))
    }
  }
  if is_pointer_c_type(tref.c_type) {
    return Some((8, 8))
  }
  match tref.name {
    "gboolean"
    | "gint"
    | "guint"
    | "gint32"
    | "guint32"
    | "gunichar"
    | "gfloat" => return Some((4, 4))
    "gint8" | "guint8" | "gchar" | "guchar" => return Some((1, 1))
    "gint16" | "guint16" | "gshort" | "gushort" => return Some((2, 2))
    "gint64"
    | "guint64"
    | "glong"
    | "gulong"
    | "gssize"
    | "gsize"
    | "gintptr"
    | "guintptr"
    | "GType"
    | "gdouble"
    | "utf8"
    | "filename"
    | "gpointer"
    | "gconstpointer" => return Some((8, 8))
    _ => ()
  }
  let (tns, tname) = split_qname(cur_ns, tref.name)
  match world.enums.get(tns) {
    Some(em) => if em.contains(tname) { return Some((4, 4)) }
    None => ()
  }
  match world.aliases.get(tns) {
    Some(am) =>
      match am.get(tname) {
        Some(target) =>
          return field_type_c_layout(world, tns, target, depth + 1)
        None => ()
      }
    None => ()
  }
  match world.records.get(tns) {
    Some(rm) =>
      match rm.get(tname) {
        Some(rec) => return record_c_layout(world, tns, rec, depth + 1)
        None => ()
      }
    None => ()
  }
  None
}

///|
fn gir_field_c_layout(
  world : GirWorld,
  cur_ns : String,
  fld : GirField,
  depth : Int32,
) -> (Int32, Int32)? {
  if fld.has_bits {
    return None
  }
  if fld.is_callback {
    return Some((8, 8))
  }
  field_type_c_layout(world, cur_ns, fld.type_ref, depth)
}

///|
fn record_c_layout(
  world : GirWorld,
  cur_ns : String,
  rec : GirRecord,
  depth : Int32,
) -> (Int32, Int32)? {
  if depth > 12 {
    return None
  }
  if rec.c_type == "graphene_simd4f_t" {
    return Some((16, 16))
  }
  if rec.c_type == "graphene_simd4x4f_t" {
    return Some((64, 16))
  }
  if rec.name == "_Value__data__union" {
    return Some((8, 8))
  }
  if rec.opaque_flag ||
    rec.disguised ||
    (rec.fields.is_empty() && rec.unions.is_empty()) {
    return None
  }
  let mut off = 0
  let mut max_al = 1
  for fld in rec.fields {
    match gir_field_c_layout(world, cur_ns, fld, depth + 1) {
      Some((sz, al)) => {
        off = align_up(off, al) + sz
        if al > max_al {
          max_al = al
        }
      }
      None => return None
    }
  }
  for un in rec.unions {
    let mut u_sz = 0
    let mut u_al = 1
    for uf in un.fields {
      match gir_field_c_layout(world, cur_ns, uf, depth + 1) {
        Some((sz, al)) => {
          if sz > u_sz {
            u_sz = sz
          }
          if al > u_al {
            u_al = al
          }
        }
        None => return None
      }
    }
    for sub_flds in un.subrecords {
      let mut s_off = 0
      let mut s_al = 1
      for sf in sub_flds {
        match gir_field_c_layout(world, cur_ns, sf, depth + 1) {
          Some((sz, al)) => {
            s_off = align_up(s_off, al) + sz
            if al > s_al {
              s_al = al
            }
          }
          None => return None
        }
      }
      let s_tot = align_up(s_off, s_al)
      if s_tot > u_sz {
        u_sz = s_tot
      }
      if s_al > u_al {
        u_al = s_al
      }
    }
    if u_sz > 0 {
      let aligned_u_sz = align_up(u_sz, u_al)
      off = align_up(off, u_al) + aligned_u_sz
      if u_al > max_al {
        max_al = u_al
      }
    }
  }
  let total = align_up(off, max_al)
  if total <= 0 {
    None
  } else {
    Some((total, max_al))
  }
}

///|
fn is_plain_value_struct_eligible(rec : GirRecord) -> Bool {
  if !rec.glib_is_gtype_struct_for.is_empty() ||
    rec.disguised ||
    rec.opaque_flag {
    return false
  }
  match rec.name {
    "Mutex"
    | "RecMutex"
    | "RWLock"
    | "Cond"
    | "Private"
    | "Once"
    | "HookList" => return false
    _ => ()
  }
  for fld in rec.fields {
    if fld.is_callback {
      return false
    }
  }
  true
}

///|
/// Resolve copy/free functions for a record (explicit config > methods > GType > plain value struct).
fn resolve_record_ops(
  world : GirWorld,
  ns : String,
  rec : GirRecord,
) -> (String, String, String)? {
  let pkg = world.pkg_for_ns(ns)
  let gt = if rec.glib_get_type == "intern" { "" } else { rec.glib_get_type }
  match world.configs.get(pkg) {
    Some(cfg) =>
      match cfg.boxed.get(rec.name) {
        Some(ov) => return Some((gt, ov.copy_fn, ov.free_fn))
        None => ()
      }
    None => ()
  }
  let mut copy_fn = ""
  let mut free_fn = ""
  let max_v = world.max_ver_for_ns(ns)
  for m in rec.methods {
    if !version_allowed(m.version, max_v) {
      continue
    }
    if (m.name == "copy" || m.name == "ref") &&
      m.params.is_empty() &&
      !m.c_identifier.is_empty() {
      copy_fn = m.c_identifier
    } else if (m.name == "free" || m.name == "unref") &&
      m.params.is_empty() &&
      !m.c_identifier.is_empty() {
      free_fn = m.c_identifier
    }
  }
  if !gt.is_empty() || (!copy_fn.is_empty() && !free_fn.is_empty()) {
    Some((gt, copy_fn, free_fn))
  } else if is_plain_value_struct_eligible(rec) {
    match record_c_layout(world, ns, rec, 0) {
      Some((sz, _)) => Some(("", "__memcopy__:\{sz}", "g_free"))
      None => None
    }
  } else {
    None
  }
}

///|
fn is_pointer_c_type(c_type : String) -> Bool {
  c_type.contains("*") || c_type == "gpointer" || c_type == "gconstpointer"
}

///|
fn resolve_type(
  world : GirWorld,
  cur_ns : String,
  tref : GirTypeRef,
  allowed_pkgs : Map[String, Bool],
  depth : Int32,
  allow_by_value~ : Bool = false,
) -> Result[MbtTypeKind, String] {
  if depth > 12 {
    return Err("alias cycle")
  }
  if tref.is_array {
    if tref.zero_terminated &&
      tref.array_len_param is None &&
      tref.fixed_size is None &&
      !tref.c_type.contains("***") {
      match tref.elem {
        Some(el) if el.name == "utf8" || el.name == "filename" =>
          return Ok(TStrv)
        _ => ()
      }
    }
    return Err("array type not yet supported")
  }
  let n = tref.name
  if n == "varargs" {
    return Err("varargs")
  }
  if n.is_empty() || n == "none" {
    return Ok(TUnit)
  }
  if n == "gboolean" {
    return Ok(TBool)
  }
  if n == "gint8" {
    return Ok(TI8)
  }
  if n == "gint16" || n == "gshort" {
    return Ok(TI16)
  }
  if n == "gint" || n == "gint32" {
    return Ok(TI32)
  }
  if n == "gint64" ||
    n == "glong" ||
    n == "gssize" ||
    n == "goffset" ||
    n == "gintptr" {
    return Ok(TI64)
  }
  if n == "guint8" {
    return Ok(TU8)
  }
  if n == "guint16" || n == "gushort" {
    return Ok(TU16)
  }
  if n == "guint" || n == "guint32" || n == "gunichar" {
    return Ok(TU32)
  }
  if n == "guint64" || n == "gulong" || n == "gsize" || n == "guintptr" {
    return Ok(TU64)
  }
  if n == "gfloat" {
    return Ok(TF32)
  }
  if n == "gdouble" {
    return Ok(TF64)
  }
  if n == "GType" {
    return Ok(TGType)
  }
  if n == "utf8" {
    return Ok(TString(false))
  }
  if n == "filename" {
    return Ok(TString(true))
  }
  if n == "gpointer" ||
    n == "gconstpointer" ||
    n == "GLib.DestroyNotify" ||
    n == "GObject.Callback" {
    return Err("untyped pointer / callback (\{n})")
  }
  // Named type (possibly cross-namespace)
  let (tns, tname) = split_qname(cur_ns, n)
  let tpkg = world.pkg_for_ns(tns)
  if !allowed_pkgs.contains(tpkg) {
    return Err("unimported package \{tpkg} (\{tns}.\{tname})")
  }
  let max_v = world.max_ver_for_ns(tns)
  // Follow alias
  match world.aliases.get(tns) {
    Some(am) =>
      match am.get(tname) {
        Some(target) =>
          if version_allowed("", max_v) {
            // Preserve pointer-ness if alias c_type or outer tref was pointer
            let inner = resolve_type(
              world,
              tns,
              target,
              allowed_pkgs,
              depth + 1,
            )
            return inner
          }
        None => ()
      }
    None => ()
  }
  // Check enum / bitfield
  match world.enums.get(tns) {
    Some(em) =>
      match em.get(tname) {
        Some(en) => {
          if !version_allowed(en.version, max_v) {
            return Err("enum \{tns}.\{tname} newer than max_version")
          }
          if en.deprecated && world.skip_deprecated_for(tns, en.name) {
            return Err("deprecated enum \{tns}.\{tname}")
          }
          return if en.is_bitfield {
            Ok(TBitfield(tpkg, sanitize_type_name(en.name)))
          } else {
            Ok(TEnum(tpkg, sanitize_type_name(en.name)))
          }
        }
        None => ()
      }
    None => ()
  }
  // Check interface
  match world.interfaces.get(tns) {
    Some(im) =>
      match im.get(tname) {
        Some(iface) => {
          if !version_allowed(iface.version, max_v) {
            return Err("interface \{tns}.\{tname} newer than max_version")
          }
          if iface.deprecated && world.skip_deprecated_for(tns, iface.name) {
            return Err("deprecated interface \{tns}.\{tname}")
          }
          return Ok(TGObject(tpkg, sanitize_type_name(iface.name)))
        }
        None => ()
      }
    None => ()
  }
  // Check class (GObject vs fundamental boxed)
  match world.classes.get(tns) {
    Some(cm) =>
      match cm.get(tname) {
        Some(cl) => {
          if !version_allowed(cl.version, max_v) {
            return Err("class \{tns}.\{tname} newer than max_version")
          }
          if cl.deprecated && world.skip_deprecated_for(tns, cl.name) {
            return Err("deprecated class \{tns}.\{tname}")
          }
          if world.is_gobject_class(tns, cl.name) {
            return Ok(TGObject(tpkg, sanitize_type_name(cl.name)))
          } else {
            let (gt, rfn, ufn) = world.fundamental_ref_unref(tns, cl.name)
            if !rfn.is_empty() && !ufn.is_empty() {
              return Ok(TBoxed(tpkg, sanitize_type_name(cl.name), gt, rfn, ufn))
            }
            return Err("fundamental class \{tns}.\{tname} without ref/unref")
          }
        }
        None => ()
      }
    None => ()
  }
  // Check record (must be passed/returned by pointer or have boxed ops)
  match world.records.get(tns) {
    Some(rm) =>
      match rm.get(tname) {
        Some(rec) => {
          if !version_allowed(rec.version, max_v) {
            return Err("record \{tns}.\{tname} newer than max_version")
          }
          if rec.deprecated && world.skip_deprecated_for(tns, rec.name) {
            return Err("deprecated record \{tns}.\{tname}")
          }
          if !rec.glib_is_gtype_struct_for.is_empty() ||
            (
              rec.disguised &&
              (rec.glib_get_type.is_empty() || rec.glib_get_type == "intern")
            ) {
            return Err("disguised/class record \{tns}.\{tname}")
          }
          if !allow_by_value &&
            !is_pointer_c_type(tref.c_type) &&
            !tref.c_type.is_empty() {
            return Err("by-value struct \{tref.c_type} not yet supported")
          }
          match resolve_record_ops(world, tns, rec) {
            Some((gt, cfn, ffn)) =>
              return Ok(
                TBoxed(tpkg, sanitize_type_name(rec.name), gt, cfn, ffn),
              )
            None =>
              return Err("record \{tns}.\{tname} without GType or copy/free")
          }
        }
        None => ()
      }
    None => ()
  }
  Err("unresolved type \{tns}.\{tname}")
}

///|
/// Convert any GIR identifier to MoonBit `PascalCase` (safe for types & variants).
pub fn sanitize_type_name(raw : String) -> String {
  let parts : Array[String] = []
  let cur = StringBuilder()
  for ch in raw {
    if ch == '_' || ch == '-' || ch == ' ' || ch == '.' {
      let s = cur.to_string()
      if !s.is_empty() {
        parts.push(s)
        cur.reset()
      }
    } else {
      if ch.is_ascii_uppercase() && !cur.is_empty() {
        // Keep existing CamelCase boundaries
        let prev = cur.to_string()
        let last = prev
          .code_unit_at(prev.length() - 1)
          .to_int()
          .unsafe_to_char()
        if last.is_ascii_lowercase() {
          parts.push(prev)
          cur.reset()
        }
      }
      cur.write_char(ch)
    }
  }
  let tail = cur.to_string()
  if !tail.is_empty() {
    parts.push(tail)
  }
  let out = StringBuilder()
  for p in parts {
    let chars = p.to_array()
    for i in 0..<chars.length() {
      let ch = chars[i]
      if i == 0 {
        out.write_char(ch.to_ascii_uppercase())
      } else {
        out.write_char(ch)
      }
    }
  }
  let s = out.to_string()
  let safe = if s.is_empty() {
    "TUnknown"
  } else {
    let first = s.code_unit_at(0).to_int().unsafe_to_char()
    if first.is_ascii_digit() {
      "V" + s
    } else if !first.is_ascii_uppercase() {
      "T" + s
    } else {
      s
    }
  }
  match safe {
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
    | "FixedArray" => "G" + safe
    _ => safe
  }
}

///|

///|
/// Convert a GIR identifier (`clicked`, `focus-in-event`, `UTF8`) to MoonBit `snake_case`.
pub fn to_snake_case(raw : String) -> String {
  let out = StringBuilder()
  let mut prev_underscore = true
  let chars = raw.to_array()
  for i in 0..<chars.length() {
    let ch = chars[i]
    if ch == '-' || ch == '_' || ch == ' ' || ch == '.' {
      if !prev_underscore {
        out.write_char('_')
        prev_underscore = true
      }
    } else if ch.is_ascii_uppercase() {
      // Acronym runs collapse: `IOStream` -> `io_stream`, `GLContext` -> `gl_context`.
      // Break before an uppercase letter that follows a lowercase/digit, or
      // that starts a new word inside an uppercase run (`OS` + `tream`).
      let prev_is_upper = i > 0 && chars[i - 1].is_ascii_uppercase()
      let next_is_lower = i + 1 < chars.length() &&
        chars[i + 1].is_ascii_lowercase()
      if !prev_underscore && (!prev_is_upper || next_is_lower) {
        out.write_char('_')
      }
      out.write_char(ch.to_ascii_lowercase())
      prev_underscore = false
    } else {
      out.write_char(ch)
      prev_underscore = false
    }
  }
  let mut s = out.to_string()
  while s.has_suffix("_") && s.length() > 1 {
    s = s[:s.length() - 1].to_owned()
  }
  if s.is_empty() {
    "arg"
  } else {
    let c0 = s.code_unit_at(0).to_int().unsafe_to_char()
    let prefixed = if c0.is_ascii_digit() { "v_" + s } else { s }
    escape_mbt_ident(prefixed)
  }
}

///|
pub fn to_upper_snake(raw : String) -> String {
  let out = StringBuilder()
  let mut prev_u = true
  for ch in raw {
    if ch == '-' || ch == '_' || ch == ' ' || ch == '.' {
      if !prev_u {
        out.write_char('_')
        prev_u = true
      }
    } else {
      out.write_char(ch.to_ascii_uppercase())
      prev_u = false
    }
  }
  let mut s = out.to_string()
  while s.has_suffix("_") && s.length() > 1 {
    s = s[:s.length() - 1].to_owned()
  }
  if s.is_empty() {
    "CONST"
  } else {
    let c0 = s.code_unit_at(0).to_int().unsafe_to_char()
    if !c0.is_ascii_uppercase() {
      "C_" + s
    } else {
      s
    }
  }
}

///|
pub fn escape_mbt_ident(s : String) -> String {
  match s {
    "as"
    | "break"
    | "catch"
    | "const"
    | "continue"
    | "else"
    | "enum"
    | "extend"
    | "extern"
    | "false"
    | "fn"
    | "for"
    | "guard"
    | "if"
    | "impl"
    | "import"
    | "in"
    | "is"
    | "let"
    | "loop"
    | "match"
    | "mut"
    | "opaque"
    | "open"
    | "override"
    | "package"
    | "priv"
    | "pub"
    | "raise"
    | "readonly"
    | "ref"
    | "return"
    | "self"
    | "struct"
    | "suberror"
    | "test"
    | "throw"
    | "trait"
    | "true"
    | "try"
    | "type"
    | "typealias"
    | "use"
    | "using"
    | "while"
    | "with"
    | "init"
    | "main"
    | "abstract"
    | "final"
    | "async"
    | "await"
    | "derive"
    | "defer"
    | "yield"
    | "resume"
    | "alias"
    | "local"
    | "enumview"
    | "extenum"
    | "export"
    | "method"
    | "move"
    | "where"
    | "static"
    | "super"
    | "module"
    | "typeof"
    | "unsafe"
    | "do"
    | "Self"
    | "member"
    | "_" => s + "_"
    _ => s
  }
}

///|
/// Rename methods that collide with `IsGObject` / `GObjectClass` / `Eq` / `Hash` / `Show` / `Debug`.
fn method_mbt_name(
  cfg : TranslationConfig,
  owner : String,
  gir_name : String,
  is_gobject : Bool,
) -> String {
  let key = "\{owner}::\{gir_name}"
  match cfg.renames.get(key) {
    Some(r) => return escape_mbt_ident(r)
    None => ()
  }
  match cfg.renames.get(gir_name) {
    Some(r) => return escape_mbt_ident(r)
    None => ()
  }
  let base = to_snake_case(gir_name)
  if base == "to_string" {
    "to_str"
  } else if base == "equal" {
    "equals"
  } else if base == "hash" {
    "hash_code"
  } else if base == "output" ||
    base == "to_repr" ||
    base == "not_equal" ||
    base == "hash_combine" {
    base + "_value"
  } else if is_gobject &&
    (
      base == "as_gobject" ||
      base == "from_gobject" ||
      base == "static_gtype" ||
      base == "type_name" ||
      base == "is_a" ||
      base == "ref_count" ||
      base == "is_floating" ||
      base == "addr"
    ) {
    "gir_" + base
  } else if base == "as_" + to_snake_case(owner) ||
    base == "as_" + cfg.pkg.to_lower() + "_" + to_snake_case(owner) {
    "gir_" + base
  } else {
    base
  }
}

///|
fn is_skipped(
  cfg : TranslationConfig,
  owner : String,
  name : String,
  c_id : String,
) -> Bool {
  cfg.skiplist.contains("\{owner}::\{name}") ||
  cfg.skiplist.contains(name) ||
  (!c_id.is_empty() && cfg.skiplist.contains(c_id))
}

///|
fn has_sub(s : String, pat : String) -> Bool {
  s.contains(pat)
}

///|
fn resolve_return_type(
  world : GirWorld,
  cur_ns : String,
  tref : GirTypeRef,
  allowed_pkgs : Map[String, Bool],
  c_opt~ : GirCallable? = None,
) -> Result[MbtTypeKind, String] {
  if tref.is_array {
    match (c_opt, tref.array_len_param) {
      (Some(c), Some(len_idx)) if len_idx >= 0 && len_idx < c.params.length() => {
        let lp = c.params[len_idx]
        if lp.direction == "out" {
          match tref.elem {
            Some(el) =>
              if el.name == "utf8" || el.name == "filename" {
                return Ok(
                  TRetArray(TString(el.name == "filename"), len_idx, ""),
                )
              } else {
                match resolve_type(world, cur_ns, el, allowed_pkgs, 0) {
                  Ok(TF32) => return Ok(TRetArray(TF32, len_idx, ""))
                  Ok(TGType) => return Ok(TRetArray(TGType, len_idx, ""))
                  _ => ()
                }
              }
            None => ()
          }
        }
      }
      _ => ()
    }
  }
  if !tref.is_array {
    let (tns, tname) = split_qname(cur_ns, tref.name)
    if tns == "GLib" &&
      (tname == "List" || tname == "SList") &&
      allowed_pkgs.contains("GLib") {
      match tref.elem {
        Some(el) =>
          match resolve_type(world, cur_ns, el, allowed_pkgs, 0) {
            Ok(TGObject(p, n)) =>
              return Ok(TGList(tname == "SList", TGObject(p, n)))
            Ok(TString(is_fn)) =>
              return Ok(TGList(tname == "SList", TString(is_fn)))
            Ok(_) => return Err("GList of unsupported element type")
            Err(e) => return Err(e)
          }
        None => return Err("untyped GList")
      }
    }
  }
  resolve_type(world, cur_ns, tref, allowed_pkgs, 0)
}

///|
fn resolve_boxed_elem_struct_size(
  world : GirWorld,
  cur_ns : String,
  tref : GirTypeRef,
) -> Int32? {
  if tref.c_type.contains("**") {
    return None
  }
  let (tns, tname) = split_qname(cur_ns, tref.name)
  match world.records.get(tns) {
    Some(rm) =>
      match rm.get(tname) {
        Some(rec) =>
          match record_c_layout(world, tns, rec, 0) {
            Some((sz, _)) => Some(sz)
            None => None
          }
        None => None
      }
    None => None
  }
}

///|
fn is_supported_array_param(
  world : GirWorld,
  cur_ns : String,
  c : GirCallable,
  idx : Int32,
  allowed_pkgs : Map[String, Bool],
) -> (MbtTypeKind, Int32?, MbtTypeKind)? {
  let p = c.params[idx]
  if !p.type_ref.is_array || p.direction != "in" {
    return None
  }
  let el = match p.type_ref.elem {
    Some(e) => e
    None => return None
  }
  // Writable raw byte buffer without length parameter (e.g. Gdk.Texture::download)
  if p.type_ref.array_len_param is None &&
    p.type_ref.fixed_size is None &&
    !p.type_ref.zero_terminated &&
    !p.nullable &&
    (el.name == "guint8" || el.name == "guchar") &&
    (p.type_ref.c_type == "guchar*" || p.type_ref.c_type == "guint8*") {
    return Some((TMutByteBuf, None, TUnit))
  }
  let len_info : (Int32, MbtTypeKind)? = match p.type_ref.array_len_param {
    Some(k) if k >= 0 && k < c.params.length() && k != idx => {
      let lp = c.params[k]
      if lp.direction != "in" || lp.nullable {
        return None
      }
      match resolve_type(world, cur_ns, lp.type_ref, allowed_pkgs, 0) {
        Ok(TI32) | Ok(TU32) | Ok(TI64) | Ok(TU64) as ok_lt =>
          match ok_lt {
            Ok(lt) => Some((k, lt))
            Err(_) => return None
          }
        _ => return None
      }
    }
    Some(_) => return None
    None => None
  }
  let fixed_sz = p.type_ref.fixed_size
  if len_info is None && fixed_sz is None {
    return None
  }
  // Length-paired string array (e.g. Gdk.ContentFormats::new)
  if (el.name == "utf8" || el.name == "filename") &&
    !p.type_ref.c_type.contains("***") {
    match len_info {
      Some((k, lt)) => return Some((TStrv, Some(k), lt))
      None => return None
    }
  }
  let el_ty = match
    resolve_type(world, cur_ns, el, allowed_pkgs, 0, allow_by_value=true) {
    Ok(t) => t
    Err(_) => return None
  }
  let allow_elem = match el_ty {
    TF32 | TF64 | TI32 | TU32 | TGType | TEnum(_, _) | TBitfield(_, _) => true
    TGObject(_, _) => !p.nullable || len_info is Some(_)
    TBoxed(_, _, _, _, _) =>
      match resolve_boxed_elem_struct_size(world, cur_ns, el) {
        Some(sz) =>
          match len_info {
            Some((k, lt)) =>
              return Some((TArray(el_ty, fixed_sz, sz), Some(k), lt))
            None => return Some((TArray(el_ty, fixed_sz, sz), None, TUnit))
          }
        None => false
      }
    _ => false
  }
  if !allow_elem {
    return None
  }
  match len_info {
    Some((k, lt)) => Some((TArray(el_ty, fixed_sz, 0), Some(k), lt))
    None => Some((TArray(el_ty, fixed_sz, 0), None, TUnit))
  }
}

///|
fn is_bytes_array_param(
  world : GirWorld,
  cur_ns : String,
  c : GirCallable,
  idx : Int32,
  allowed_pkgs : Map[String, Bool],
) -> (Int32, MbtTypeKind)? {
  let p = c.params[idx]
  if !p.type_ref.is_array ||
    p.direction != "in" ||
    p.transfer != "none" ||
    p.nullable {
    return None
  }
  let len_idx = match p.type_ref.array_len_param {
    Some(k) if k >= 0 && k < c.params.length() && k != idx => k
    _ => return None
  }
  let lp = c.params[len_idx]
  if lp.direction != "in" || lp.nullable {
    return None
  }
  let is_byte_elem = match p.type_ref.elem {
    Some(el) =>
      el.name == "guint8" ||
      el.name == "gint8" ||
      el.name == "guchar" ||
      el.name == "gchar"
    None => false
  }
  let ct = p.type_ref.c_type
  let is_raw_buf = ct == "void*" ||
    ct == "const void*" ||
    ct == "gpointer" ||
    ct == "gconstpointer" ||
    ct.contains("guint8*") ||
    ct.contains("guchar*") ||
    ct.contains("unsigned char*")
  if !(is_byte_elem || is_raw_buf) {
    return None
  }
  match resolve_type(world, cur_ns, lp.type_ref, allowed_pkgs, 0) {
    Ok(TI32) | Ok(TU32) | Ok(TI64) | Ok(TU64) =>
      match resolve_type(world, cur_ns, lp.type_ref, allowed_pkgs, 0) {
        Ok(lt) => Some((len_idx, lt))
        Err(_) => None
      }
    _ => None
  }
}

///|
fn is_gpointer_param(p : GirParam) -> Bool {
  p.type_ref.name == "gpointer" || p.type_ref.name == "gconstpointer"
}

///|
fn resolve_callback_spec(
  world : GirWorld,
  cur_ns : String,
  c : GirCallable,
  cb_idx : Int32,
  allowed_pkgs : Map[String, Bool],
) -> Result[(ResolvedCallbackParam, Map[Int32, Bool]), String] {
  let p = c.params[cb_idx]
  if p.scope != "notified" && p.scope != "call" {
    return Err("unsupported callback scope '\{p.scope}'")
  }
  let u_idx = match p.closure {
    Some(u) if u >= 0 &&
      u < c.params.length() &&
      u != cb_idx &&
      is_gpointer_param(c.params[u]) => u
    _ => return Err("callback missing closure user_data")
  }
  let d_idx : Int32? = if p.scope == "notified" {
    match p.destroy {
      Some(d) if d >= 0 && d < c.params.length() && d != cb_idx && d != u_idx =>
        Some(d)
      _ => return Err("notified callback missing destroy notify")
    }
  } else {
    None
  }
  let (cbns, cbname) = split_qname(cur_ns, p.type_ref.name)
  let cb_decl = match world.callbacks.get(cbns) {
    Some(m) =>
      match m.get(cbname) {
        Some(decl) => decl
        None => return Err("unknown callback \{cbns}.\{cbname}")
      }
    None => return Err("unknown callback namespace \{cbns}")
  }
  let cb_ret = match
    resolve_type(world, cbns, cb_decl.ret.type_ref, allowed_pkgs, 0) {
    Ok(TUnit) => TUnit
    Ok(TBool) => TBool
    Ok(TI32) => TI32
    Ok(_) => return Err("unsupported callback return type")
    Err(e) => return Err("callback return: \{e}")
  }
  let cb_params : Array[ResolvedParam] = []
  let consumed : Map[Int32, Bool] = Map([])
  consumed.set(u_idx, true)
  match d_idx {
    Some(d) => consumed.set(d, true)
    None => ()
  }
  for i in 0..<cb_decl.params.length() {
    let cp = cb_decl.params[i]
    if cp.direction != "in" {
      return Err("out callback param")
    }
    // Trailing/closure gpointer user_data in the C callback signature
    if is_gpointer_param(cp) &&
      (
        cp.name == "user_data" ||
        cp.name == "data" ||
        i == cb_decl.params.length() - 1
      ) {
      continue
    }
    let ty = match resolve_type(world, cbns, cp.type_ref, allowed_pkgs, 0) {
      Ok(TString(fn_)) => TString(fn_)
      Ok(TGObject(gp, gn)) => TGObject(gp, gn)
      Ok(TBoxed(bp, bn, gt, cf, ff)) => TBoxed(bp, bn, gt, cf, ff)
      Ok(TEnum(ep, en)) => TEnum(ep, en)
      Ok(TBitfield(fp, fn_)) => TBitfield(fp, fn_)
      Ok(TBool)
      | Ok(TI8)
      | Ok(TI16)
      | Ok(TI32)
      | Ok(TI64)
      | Ok(TU8)
      | Ok(TU16)
      | Ok(TU32)
      | Ok(TU64)
      | Ok(TF32)
      | Ok(TF64) as ok_t =>
        match ok_t {
          Ok(t) => t
          Err(_) => return Err("unreachable")
        }
      Ok(_) => return Err("unsupported callback param type")
      Err(e) => return Err("callback param '\{cp.name}': \{e}")
    }
    cb_params.push({
      name: to_snake_case(cp.name),
      ty,
      nullable: cp.nullable,
      transfer: "none",
      c_type: cp.type_ref.c_type,
      c_pos: i,
      bytes_len_pos: None,
      bytes_len_ty: TUnit,
    })
  }
  if cb_params.length() > 8 {
    return Err("callback with > 8 params")
  }
  Ok(
    (
      {
        mbt_name: to_snake_case(p.name),
        scope: p.scope,
        nullable: p.nullable,
        cb_c_pos: cb_idx,
        userdata_c_pos: u_idx,
        destroy_c_pos: d_idx,
        params: cb_params,
        ret_ty: cb_ret,
      },
      consumed,
    ),
  )
}

///|
fn is_safe_nogil(
  cfg : TranslationConfig,
  owner : String,
  c : GirCallable,
  mbt_name : String,
  params : Array[ResolvedParam],
  out_params : Array[OutParamKind],
  has_cb : Bool,
  is_interface_method : Bool,
) -> Bool {
  if cfg.nogil.contains(c.c_identifier) ||
    cfg.nogil.contains("\{owner}::\{c.name}") ||
    cfg.nogil.contains(c.name) {
    return true
  }
  if c.throws || !out_params.is_empty() || has_cb || is_interface_method {
    return false
  }
  for p in params {
    if p.ty is TStrv ||
      p.ty is TBytes ||
      p.ty is TArray(_, _, _) ||
      p.ty is TMutByteBuf {
      return false
    }
  }
  let leaf_prefix = mbt_name.has_prefix("get_") ||
    mbt_name.has_prefix("is_") ||
    mbt_name.has_prefix("has_")
  let leaf_exact = mbt_name == "equal" ||
    mbt_name == "equals" ||
    mbt_name == "hash_code" ||
    mbt_name == "compare" ||
    mbt_name == "length" ||
    mbt_name == "size" ||
    mbt_name == "width" ||
    mbt_name == "height" ||
    mbt_name == "get_type" ||
    mbt_name == "major_version" ||
    mbt_name == "minor_version" ||
    mbt_name == "micro_version" ||
    mbt_name == "check_version"
  if !(leaf_prefix || leaf_exact) {
    return false
  }
  for
    bad in [
      "run", "wait", "poll", "iterate", "read", "write", "load", "save", "open",
      "close", "connect", "emit", "activate", "present", "show", "destroy", "unref",
      "flush", "sync", "exec", "spawn", "query_info", "enumerate", "mount", "unmount",
      "send", "recv", "resolve", "lookup", "parse", "new_from_file", "dispatch",
      "main", "async", "finish", "get_property", "get_properties", "get_default",
      "default_", "get_n_items", "get_item", "get_current_image", "get_intrinsic",
      "preferred_size", "request_mode",
    ] {
    if has_sub(c.c_identifier, bad) {
      return false
    }
  }
  true
}

///|
fn is_scalar_out_ty(ty : MbtTypeKind) -> Bool {
  match ty {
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
    | TGType
    | TEnum(_, _)
    | TBitfield(_, _) => true
    _ => false
  }
}

///|
fn resolve_callable(
  world : GirWorld,
  cfg : TranslationConfig,
  cur_ns : String,
  owner : String,
  c : GirCallable,
  allowed_pkgs : Map[String, Bool],
  is_gobject : Bool,
  allow_override_ret : MbtTypeKind?,
  self_boxed_copy : String,
  is_interface_method~ : Bool = false,
) -> Result[ResolvedCallable, String] {
  if !version_allowed(c.version, cfg.max_version) {
    return Err("version \{c.version} > \{cfg.max_version}")
  }
  if cfg.skip_deprecated &&
    c.deprecated &&
    !cfg.allowlist.contains(c.name) &&
    !cfg.allowlist.contains("\{owner}::\{c.name}") &&
    !cfg.allowlist.contains(c.c_identifier) &&
    !cfg.keep.contains(c.name) &&
    !cfg.keep.contains("\{owner}::\{c.name}") &&
    !cfg.keep.contains(c.c_identifier) {
    return Err("deprecated")
  }
  if !c.introspectable {
    return Err("not introspectable")
  }
  if !c.shadowed_by.is_empty() {
    return Err("shadowed by \{c.shadowed_by}")
  }
  if !c.moved_to.is_empty() {
    return Err("moved to \{c.moved_to}")
  }
  if c.c_identifier.is_empty() {
    return Err("missing c:identifier")
  }
  if is_skipped(cfg, owner, c.name, c.c_identifier) {
    return Err("skiplist")
  }
  if !cfg.allowlist.is_empty() &&
    !cfg.allowlist.contains(owner) &&
    !cfg.allowlist.contains("\{owner}::\{c.name}") &&
    !cfg.allowlist.contains(c.c_identifier) &&
    !cfg.allowlist.contains(c.name) {
    return Err("not in allowlist")
  }
  let self_transfer_full = c.instance_transfer == "full"
  if self_transfer_full && !is_gobject && self_boxed_copy.is_empty() {
    return Err("transfer-full instance parameter")
  }

  let consumed : Map[Int32, Bool] = Map([])
  let bytes_len_map : Map[Int32, (Int32, MbtTypeKind)] = Map([])
  let array_param_map : Map[Int32, (MbtTypeKind, Int32?, MbtTypeKind)] = Map([])
  let mut cb_param : ResolvedCallbackParam? = None

  // Pre-scan for return-value length out param
  if c.ret.type_ref.is_array {
    match c.ret.type_ref.array_len_param {
      Some(li) if li >= 0 &&
        li < c.params.length() &&
        c.params[li].direction == "out" =>
        match
          resolve_return_type(
            world,
            cur_ns,
            c.ret.type_ref,
            allowed_pkgs,
            c_opt=Some(c),
          ) {
          Ok(TRetArray(_, _, _)) => consumed.set(li, true)
          _ => ()
        }
      _ => ()
    }
  }

  let arr_len_consumed : Map[Int32, Bool] = Map([])
  // Pre-scan for (buffer, len) byte pairs, arrays, and notified/call callbacks
  for idx in 0..<c.params.length() {
    if consumed.contains(idx) {
      continue
    }
    let p = c.params[idx]
    if p.direction == "in" && (p.scope == "notified" || p.scope == "call") {
      if cb_param is Some(_) {
        return Err("multiple callback params")
      }
      match resolve_callback_spec(world, cur_ns, c, idx, allowed_pkgs) {
        Ok((spec, cb_cons)) => {
          cb_param = Some(spec)
          consumed.set(idx, true)
          for k, v in cb_cons {
            consumed.set(k, v)
          }
        }
        Err(e) => return Err(e)
      }
      continue
    }
    match is_bytes_array_param(world, cur_ns, c, idx, allowed_pkgs) {
      Some((len_idx, len_ty)) =>
        if !consumed.contains(len_idx) {
          consumed.set(len_idx, true)
          bytes_len_map.set(idx, (len_idx, len_ty))
          continue
        }
      None => ()
    }
    match is_supported_array_param(world, cur_ns, c, idx, allowed_pkgs) {
      Some((arr_ty, opt_len_idx, len_ty)) =>
        match opt_len_idx {
          Some(li) =>
            if !consumed.contains(li) || arr_len_consumed.contains(li) {
              consumed.set(li, true)
              arr_len_consumed.set(li, true)
              array_param_map.set(idx, (arr_ty, Some(li), len_ty))
            }
          None => array_param_map.set(idx, (arr_ty, None, len_ty))
        }
      None => ()
    }
  }

  let rparams : Array[ResolvedParam] = []
  let seen_names : Map[String, Int32] = Map([])
  let out_params : Array[OutParamKind] = []

  for idx in 0..<c.params.length() {
    if consumed.contains(idx) {
      continue
    }
    let p = c.params[idx]
    if p.direction == "out" {
      if c.throws || cb_param is Some(_) {
        return Err("out/inout param '\{p.name}'")
      }
      let oty = match resolve_type(world, cur_ns, p.type_ref, allowed_pkgs, 0) {
        Ok(t) => t
        Err(e) => return Err("out param '\{p.name}': \{e}")
      }
      if p.caller_allocates {
        match oty {
          TBoxed(_, _, gt, copy_fn, _) if !gt.is_empty() || !copy_fn.is_empty() => {
            let (rtns, rname) = split_qname(cur_ns, p.type_ref.name)
            let sz_opt = match world.records.get(rtns) {
              Some(rm) =>
                match rm.get(rname) {
                  Some(rec) => record_c_layout(world, rtns, rec, 0)
                  None => None
                }
              None => None
            }
            match sz_opt {
              Some((sz, _)) =>
                out_params.push(
                  OutStruct(
                    {
                      name: to_snake_case(p.name),
                      ty: oty,
                      nullable: p.nullable,
                      transfer: p.transfer,
                      c_type: p.type_ref.c_type,
                      c_pos: idx,
                      bytes_len_pos: None,
                      bytes_len_ty: TUnit,
                    },
                    gt,
                    sz,
                  ),
                )
              None => return Err("out/inout param '\{p.name}'")
            }
          }
          _ => return Err("out/inout param '\{p.name}'")
        }
      } else {
        let op_rec : ResolvedParam = {
          name: to_snake_case(p.name),
          ty: oty,
          nullable: p.nullable,
          transfer: p.transfer,
          c_type: p.type_ref.c_type,
          c_pos: idx,
          bytes_len_pos: None,
          bytes_len_ty: TUnit,
        }
        match oty {
          TUnit => return Err("void out param '\{p.name}'")
          TString(_) | TStrv | TGObject(_, _) | TBoxed(_, _, _, _, _) =>
            out_params.push(OutPtr(op_rec))
          _ =>
            if is_scalar_out_ty(oty) {
              out_params.push(OutScalar(op_rec))
            } else {
              return Err("out/inout param '\{p.name}'")
            }
        }
      }
      continue
    }
    if p.direction != "in" {
      return Err("out/inout param '\{p.name}'")
    }
    let (ty0, len_pos_opt, len_ty_val) = match bytes_len_map.get(idx) {
      Some((lp, lt)) => (TBytes, Some(lp), lt)
      None =>
        match array_param_map.get(idx) {
          Some((aty, lp_opt, lt)) => (aty, lp_opt, lt)
          None =>
            match resolve_type(world, cur_ns, p.type_ref, allowed_pkgs, 0) {
              Ok(t) => (t, None, TUnit)
              Err(e) => return Err("param '\{p.name}': \{e}")
            }
        }
    }
    let ty = if cur_ns == "GObject" &&
      p.name == "handler_id" &&
      (
        c.c_identifier == "g_signal_handler_block" ||
        c.c_identifier == "g_signal_handler_unblock" ||
        c.c_identifier == "g_signal_handler_disconnect" ||
        c.c_identifier == "g_signal_handler_is_connected"
      ) {
      TSignalHandlerId
    } else {
      ty0
    }
    if p.transfer == "full" {
      let allow_full = match ty {
        TGObject(_, _) => true
        TBoxed(_, _, _, copy_fn, _) => !copy_fn.is_empty()
        TArray(TGObject(_, _), _, _) => true
        _ => false
      }
      if !allow_full {
        return Err("transfer-full param '\{p.name}'")
      }
    }
    match ty {
      TUnit => return Err("void param '\{p.name}'")
      TString(_)
      | TStrv
      | TBytes
      | TArray(_, _, _)
      | TGObject(_, _)
      | TBoxed(_, _, _, _, _) => ()
      TMutByteBuf => ()
      _ => if p.nullable { return Err("nullable primitive param '\{p.name}'") }
    }
    let mut pname = to_snake_case(p.name)
    if pname == "self" {
      pname = "self_"
    }
    match seen_names.get(pname) {
      Some(cnt) => {
        seen_names.set(pname, cnt + 1)
        pname = "\{pname}_\{cnt}"
      }
      None => seen_names.set(pname, 1)
    }
    rparams.push({
      name: pname,
      ty,
      nullable: p.nullable,
      transfer: p.transfer,
      c_type: p.type_ref.c_type,
      c_pos: idx,
      bytes_len_pos: len_pos_opt,
      bytes_len_ty: len_ty_val,
    })
  }

  // Curated `[nonnull]` pins (API_CONSISTENCY.md D10): everyday setters and
  // constructors take a non-optional value even when the GIR says nullable.
  let pin_all = cfg.nonnull.contains("\{owner}::\{c.name}")
  for k in 0..<rparams.length() {
    let rp = rparams[k]
    if rp.nullable &&
      (pin_all || cfg.nonnull.contains("\{owner}::\{c.name}:\{rp.name}")) {
      rparams[k] = { ..rp, nullable: false, }
    }
  }

  let raw_ret_ty = match allow_override_ret {
    Some(override_ty) =>
      match
        resolve_return_type(
          world,
          cur_ns,
          c.ret.type_ref,
          allowed_pkgs,
          c_opt=Some(c),
        ) {
        Ok(TGObject(_, _)) => override_ty
        Ok(t) => t
        Err(e) => return Err("return: \{e}")
      }
    None =>
      match
        resolve_return_type(
          world,
          cur_ns,
          c.ret.type_ref,
          allowed_pkgs,
          c_opt=Some(c),
        ) {
        Ok(TU64) if cur_ns == "GObject" &&
          (
            c.c_identifier == "g_signal_connect_closure" ||
            c.c_identifier == "g_signal_connect_closure_by_id"
          ) => TSignalHandlerId
        Ok(t) => t
        Err(e) => return Err("return: \{e}")
      }
  }

  let (ret_ty, ret_nullable) = if out_params.is_empty() {
    let null_flag = if c.throws {
      match raw_ret_ty {
        TGObject(_, _)
        | TBoxed(_, _, _, _, _)
        | TString(_)
        | TStrv
        | TRetArray(_, _, _) => false
        TGList(_, _) => false
        _ => c.ret.nullable
      }
    } else if raw_ret_ty is TGList(_, _) || raw_ret_ty is TRetArray(_, _, _) {
      false
    } else {
      c.ret.nullable
    }
    (raw_ret_ty, null_flag)
  } else {
    if out_params.length() > 8 {
      return Err("more than 8 out params")
    }
    if raw_ret_ty is TBool || raw_ret_ty is TUnit {
      if out_params.length() > 1 {
        (TUnit, raw_ret_ty is TBool)
      } else {
        match out_params[0] {
          OutPtr(op) | OutStruct(op, _, _) => (op.ty, raw_ret_ty is TBool)
          OutScalar(op) => (op.ty, raw_ret_ty is TBool)
        }
      }
    } else {
      // Non-void/bool primary return + out params -> tuple (primary, outs...)
      (raw_ret_ty, c.ret.nullable)
    }
  }

  let mbt_name = method_mbt_name(cfg, owner, c.name, is_gobject)
  let nogil = is_safe_nogil(
    cfg,
    owner,
    c,
    mbt_name,
    rparams,
    out_params,
    cb_param is Some(_),
    is_interface_method,
  )
  Ok({
    kind: c.kind,
    gir_name: c.name,
    mbt_name,
    c_identifier: c.c_identifier,
    doc: c.doc,
    throws: c.throws,
    nogil,
    self_transfer_full,
    self_copy_fn: if self_transfer_full {
      self_boxed_copy
    } else {
      ""
    },
    c_arity: c.params.length(),
    out_params,
    cb_param,
    raw_ret_ty,
    params: rparams,
    ret_ty,
    ret_nullable,
    ret_transfer: c.ret.transfer,
    ret_c_type: c.ret.type_ref.c_type,
  })
}

///|
fn resolve_async_pair(
  world : GirWorld,
  cfg : TranslationConfig,
  cur_ns : String,
  owner : String,
  start_c : GirCallable,
  methods_by_name : Map[String, GirCallable],
  allowed_pkgs : Map[String, Bool],
) -> Result[ResolvedAsyncMethod, String] {
  if !version_allowed(start_c.version, cfg.max_version) {
    return Err("version")
  }
  if cfg.skip_deprecated &&
    start_c.deprecated &&
    !cfg.allowlist.contains(start_c.name) &&
    !cfg.keep.contains(start_c.name) {
    return Err("deprecated")
  }
  if !start_c.introspectable ||
    start_c.c_identifier.is_empty() ||
    !start_c.shadowed_by.is_empty() ||
    !start_c.moved_to.is_empty() ||
    is_skipped(cfg, owner, start_c.name, start_c.c_identifier) {
    return Err("skipped")
  }
  let mut cb_pos = -1
  let mut userdata_pos = -1
  for i in 0..<start_c.params.length() {
    let p = start_c.params[i]
    if p.type_ref.name == "Gio.AsyncReadyCallback" ||
      p.type_ref.name == "AsyncReadyCallback" {
      cb_pos = i
      userdata_pos = match p.closure {
        Some(u) if u >= 0 && u < start_c.params.length() && u != i => u
        _ =>
          if i + 1 < start_c.params.length() &&
            is_gpointer_param(start_c.params[i + 1]) {
            i + 1
          } else {
            -1
          }
      }
      break
    }
  }
  if cb_pos < 0 || userdata_pos < 0 {
    return Err("no AsyncReadyCallback")
  }
  let fin_name = if !start_c.finish_func.is_empty() {
    start_c.finish_func
  } else if start_c.name.has_suffix("_async") {
    start_c.name[:start_c.name.length() - 6].to_owned() + "_finish"
  } else {
    start_c.name + "_finish"
  }
  let fin_c = match methods_by_name.get(fin_name) {
    Some(f) => f
    None => return Err("missing finish_func \{fin_name}")
  }
  if !version_allowed(fin_c.version, cfg.max_version) ||
    !fin_c.introspectable ||
    fin_c.c_identifier.is_empty() ||
    is_skipped(cfg, owner, fin_c.name, fin_c.c_identifier) {
    return Err("finish skipped")
  }
  // Finish must take AsyncResult in-param, optionally followed by nullable out-params
  if fin_c.params.is_empty() || fin_c.params[0].direction != "in" {
    return Err("finish missing AsyncResult param")
  }
  for k in 1..<fin_c.params.length() {
    let fp = fin_c.params[k]
    if fp.direction != "out" || !fp.nullable {
      return Err("finish takes non-nullable extra param")
    }
  }
  let finish_extra_nulls = fin_c.params.length() - 1
  let fin_p0 = fin_c.params[0].type_ref.name
  if fin_p0 != "Gio.AsyncResult" && fin_p0 != "AsyncResult" {
    return Err("finish param is not AsyncResult")
  }
  let ret_ty = match
    resolve_return_type(world, cur_ns, fin_c.ret.type_ref, allowed_pkgs) {
    Ok(t) => t
    Err(e) => return Err("finish return: \{e}")
  }
  let ret_nullable = if fin_c.throws {
    match ret_ty {
      TGObject(_, _)
      | TBoxed(_, _, _, _, _)
      | TString(_)
      | TStrv
      | TGList(_, _) => false
      _ => fin_c.ret.nullable
    }
  } else if ret_ty is TGList(_, _) {
    false
  } else {
    fin_c.ret.nullable
  }

  let consumed : Map[Int32, Bool] = Map([])
  consumed.set(cb_pos, true)
  consumed.set(userdata_pos, true)
  let bytes_len_map : Map[Int32, (Int32, MbtTypeKind)] = Map([])
  for idx in 0..<start_c.params.length() {
    if consumed.contains(idx) {
      continue
    }
    match is_bytes_array_param(world, cur_ns, start_c, idx, allowed_pkgs) {
      Some((lp, lt)) if !consumed.contains(lp) => {
        consumed.set(lp, true)
        bytes_len_map.set(idx, (lp, lt))
      }
      _ => ()
    }
  }

  let rparams : Array[ResolvedParam] = []
  let mut cancellable_idx : Int32? = None
  for idx in 0..<start_c.params.length() {
    if consumed.contains(idx) {
      continue
    }
    let p = start_c.params[idx]
    if p.direction != "in" || p.transfer == "full" {
      return Err("async unsupported param '\{p.name}'")
    }
    let (ty, lpos, lty) = match bytes_len_map.get(idx) {
      Some((lp, lt)) => (TBytes, Some(lp), lt)
      None =>
        match resolve_type(world, cur_ns, p.type_ref, allowed_pkgs, 0) {
          Ok(t) => (t, None, TUnit)
          Err(e) => return Err("async param '\{p.name}': \{e}")
        }
    }
    match ty {
      TGObject("Gio", "Cancellable") => cancellable_idx = Some(rparams.length())
      TUnit => return Err("void async param")
      TString(_) | TStrv | TGObject(_, _) | TBoxed(_, _, _, _, _) | TBytes => ()
      _ => if p.nullable { return Err("nullable primitive async param") }
    }
    let mut pname = to_snake_case(p.name)
    if pname == "self" {
      pname = "self_"
    }
    rparams.push({
      name: pname,
      ty,
      nullable: p.nullable,
      transfer: p.transfer,
      c_type: p.type_ref.c_type,
      c_pos: idx,
      bytes_len_pos: lpos,
      bytes_len_ty: lty,
    })
  }
  let raw_async_name = if start_c.name.has_suffix("_async") {
    start_c.name
  } else {
    start_c.name + "_async"
  }
  let mbt_name = method_mbt_name(cfg, owner, raw_async_name, true)
  Ok({
    mbt_name,
    start_c_id: start_c.c_identifier,
    finish_c_id: fin_c.c_identifier,
    doc: start_c.doc,
    throws: fin_c.throws,
    finish_extra_nulls,
    c_arity: start_c.params.length(),
    cb_c_pos: cb_pos,
    userdata_c_pos: userdata_pos,
    cancellable_idx,
    params: rparams,
    ret_ty,
    ret_nullable,
    ret_transfer: fin_c.ret.transfer,
  })
}

///|
fn resolve_signal(
  world : GirWorld,
  cfg : TranslationConfig,
  cur_ns : String,
  owner : String,
  s : GirSignal,
  allowed_pkgs : Map[String, Bool],
) -> Result[ResolvedSignal, String] {
  if !version_allowed(s.version, cfg.max_version) {
    return Err("version \{s.version} > \{cfg.max_version}")
  }
  if cfg.skip_deprecated && s.deprecated {
    return Err("deprecated")
  }
  if is_skipped(cfg, owner, "signal:" + s.name, "") {
    return Err("skiplist")
  }
  let ret_ty = match
    resolve_type(world, cur_ns, s.ret.type_ref, allowed_pkgs, 0) {
    Ok(TUnit)
    | Ok(TBool)
    | Ok(TEnum(_, _))
    | Ok(TBitfield(_, _))
    | Ok(TI32)
    | Ok(TU32)
    | Ok(TI64)
    | Ok(TU64)
    | Ok(TF32)
    | Ok(TF64)
    | Ok(TString(_))
    | Ok(TGObject(_, _))
    | Ok(TBoxed(_, _, _, _, _)) as ok_r =>
      match ok_r {
        Ok(t) => t
        Err(_) => return Err("unreachable")
      }
    Ok(_) => return Err("unsupported signal return type")
    Err(e) => return Err("signal return: \{e}")
  }
  let rparams : Array[ResolvedParam] = []
  for p in s.params {
    let is_out_box = p.direction == "out" && p.caller_allocates
    if p.direction != "in" && !is_out_box {
      return Err("out signal param")
    }
    let ty = match resolve_type(world, cur_ns, p.type_ref, allowed_pkgs, 0) {
      Ok(t) => t
      Err(e) => return Err("signal param '\{p.name}': \{e}")
    }
    if is_out_box && !(ty is TBoxed(_, _, _, _, _)) {
      return Err("out signal param")
    }
    let mut is_disguised_box = false
    if ty is TBoxed(_, _, _, _, _) {
      let (tns, tname) = split_qname(cur_ns, p.type_ref.name)
      match world.records.get(tns) {
        Some(rm) =>
          match rm.get(tname) {
            Some(rec) => if rec.disguised { is_disguised_box = true }
            None => ()
          }
        None => ()
      }
    }
    match ty {
      TUnit => return Err("void signal param")
      _ => ()
    }
    rparams.push({
      name: to_snake_case(p.name),
      ty,
      nullable: p.nullable,
      transfer: if is_out_box || is_disguised_box {
        "out_borrowed"
      } else {
        "none"
      },
      c_type: p.type_ref.c_type,
      c_pos: 0,
      bytes_len_pos: None,
      bytes_len_ty: TUnit,
    })
  }
  if rparams.length() > 6 {
    return Err("signal with > 6 params")
  }
  Ok({
    gir_name: s.name,
    mbt_name: "connect_" + to_snake_case(s.name),
    doc: s.doc,
    detailed: s.detailed,
    params: rparams,
    ret_ty,
  })
}

///|
/// Post-process a type's resolved methods:
/// - L4: drop `*_finish` methods whose `async fn` twin is emitted;
/// - L2: zero-argument `get_x` instance methods are named `x` unless the
///   stripped name collides with another member of the type (`taken`), a
///   keyword, or a reserved runtime name.
fn finalize_methods(
  cfg : TranslationConfig,
  owner : String,
  is_gobject : Bool,
  meths : Array[ResolvedCallable],
  async_meths : Array[ResolvedAsyncMethod],
  taken : Map[String, Bool],
) -> Array[ResolvedCallable] {
  let finish_ids : Map[String, Bool] = Map([])
  for am in async_meths {
    finish_ids.set(am.finish_c_id, true)
  }
  let out : Array[ResolvedCallable] = []
  for m in meths {
    if !finish_ids.contains(m.c_identifier) {
      out.push(m)
    }
  }
  let names : Map[String, Bool] = Map([])
  for k, _ in taken {
    names.set(k, true)
  }
  for m in out {
    names.set(m.mbt_name, true)
  }
  names.set("cast", true)
  for i in 0..<out.length() {
    let m = out[i]
    if m.kind != "method" ||
      !m.params.is_empty() ||
      m.cb_param is Some(_) ||
      !m.gir_name.has_prefix("get_") ||
      m.mbt_name != to_snake_case(m.gir_name) ||
      cfg.renames.contains("\{owner}::\{m.gir_name}") ||
      cfg.renames.contains(m.gir_name) {
      continue
    }
    let stripped = m.gir_name[4:].to_owned()
    if stripped.is_empty() {
      continue
    }
    let cand = method_mbt_name(cfg, owner, stripped, is_gobject)
    if cand != to_snake_case(stripped) ||
      cand.has_suffix("_") ||
      cand.has_prefix("v_") ||
      cand.has_prefix("as_") ||
      cand.has_prefix("set_") ||
      cand.has_prefix("connect_") ||
      names.contains(cand) {
      continue
    }
    names.set(cand, true)
    out[i] = { ..m, mbt_name: cand, }
  }
  out
}

///|
fn record_import(seen : Map[String, Bool], ty : MbtTypeKind) -> Unit {
  match ty {
    TGObject(p, _) | TBoxed(p, _, _, _, _) | TEnum(p, _) | TBitfield(p, _) =>
      seen.set(p, true)
    TGList(_, inner) | TArray(inner, _, _) | TRetArray(inner, _, _) =>
      record_import(seen, inner)
    _ => ()
  }
}

///|
/// Like `record_import` for a typed callable param/result: `GLib.Bytes` is
/// surfaced as MoonBit `Bytes` (L6), so it does not need `GLib`.
fn record_pub_import(seen : Map[String, Bool], ty : MbtTypeKind) -> Unit {
  if !(ty is TBoxed("GLib", "GBytes", _, _, _)) {
    record_import(seen, ty)
  }
}

///|
fn record_callable_imports(
  seen : Map[String, Bool],
  rc : ResolvedCallable,
) -> Unit {
  for p in rc.params {
    record_pub_import(seen, p.ty)
  }
  record_pub_import(seen, rc.ret_ty)
  for ok in rc.out_params {
    match ok {
      OutScalar(op) | OutPtr(op) | OutStruct(op, _, _) =>
        record_pub_import(seen, op.ty)
    }
  }
  match rc.cb_param {
    Some(cb) => {
      for cp in cb.params {
        record_import(seen, cp.ty)
      }
      record_import(seen, cb.ret_ty)
    }
    None => ()
  }
}

///|
fn allowed_type_name(cfg : TranslationConfig, name : String) -> Bool {
  cfg.allowlist.is_empty() || cfg.allowlist.contains(name)
}

///|
/// Resolve a single configured package into a `ResolvedPackage` ready for C/MoonBit emit.
pub fn resolve_package(
  world : GirWorld,
  cfg : TranslationConfig,
) -> Result[ResolvedPackage, String] {
  let ns_name = match world.pkg_to_ns.get(cfg.pkg) {
    Some(n) => n
    None => return Err("no GIR namespace loaded for \{cfg.pkg}")
  }
  let ns = match world.namespaces.get(ns_name) {
    Some(n) => n
    None => return Err("missing namespace \{ns_name}")
  }
  let allowed_pkgs : Map[String, Bool] = Map([])
  allowed_pkgs.set(cfg.pkg, true)
  for dep in cfg.required_crates {
    allowed_pkgs.set(dep, true)
  }

  let used_pkgs : Map[String, Bool] = Map([])
  let out_classes : Array[ResolvedClass] = []
  let out_records : Array[ResolvedRecord] = []
  let out_enums : Array[ResolvedEnum] = []
  let out_constants : Array[ResolvedConstant] = []
  let out_functions : Array[ResolvedCallable] = []
  let top_skips : Array[String] = []

  // Enums & Bitfields
  for en in ns.enums {
    if !version_allowed(en.version, cfg.max_version) ||
      (cfg.skip_deprecated && en.deprecated && !cfg.allowlist.contains(en.name)) ||
      cfg.skiplist.contains(en.name) ||
      !allowed_type_name(cfg, en.name) {
      continue
    }
    let mbt_name = sanitize_type_name(en.name)
    let members : Array[ResolvedEnumMember] = []
    let seen_m : Map[String, Bool] = Map([])
    for m in en.members {
      if !version_allowed(m.version, cfg.max_version) {
        continue
      }
      match parse_int64_str(m.value) {
        None => continue
        Some(val) => {
          if !en.is_bitfield && (val < -2147483648L || val > 2147483647L) {
            continue
          }
          if en.is_bitfield && (val < 0L || val > 4294967295L) {
            continue
          }
          let mut vn = sanitize_type_name(m.name)
          if vn == "Unknown" {
            vn = "UnknownValue"
          }
          if seen_m.contains(vn) {
            continue
          }
          seen_m.set(vn, true)
          members.push({
            mbt_name: vn,
            const_name: to_upper_snake(en.name + "_" + m.name),
            value: val,
            c_identifier: m.c_identifier,
            doc: m.doc,
          })
        }
      }
    }
    let fns : Array[ResolvedCallable] = []
    let skips : Array[String] = []
    let seen_fn : Map[String, Bool] = Map([])
    for f in en.functions {
      match
        resolve_callable(
          world,
          cfg,
          ns.name,
          en.name,
          f,
          allowed_pkgs,
          false,
          None,
          "",
        ) {
        Ok(rc) =>
          if !seen_fn.contains(rc.mbt_name) &&
            rc.mbt_name != "from_raw" &&
            rc.mbt_name != "to_raw" &&
            rc.mbt_name != "empty" &&
            rc.mbt_name != "lor" &&
            rc.mbt_name != "land" &&
            rc.mbt_name != "contains" &&
            rc.mbt_name != "is_empty" {
            seen_fn.set(rc.mbt_name, true)
            for p in rc.params {
              record_import(used_pkgs, p.ty)
            }
            record_import(used_pkgs, rc.ret_ty)
            fns.push(rc)
          }
        Err(reason) => skips.push("\{en.name}::\{f.name}: \{reason}")
      }
    }
    out_enums.push({
      pkg: cfg.pkg,
      name: mbt_name,
      c_type: en.c_type,
      is_bitfield: en.is_bitfield,
      doc: en.doc,
      members,
      functions: fns,
      skips,
    })
  }

  // Helper to collect ancestor class chain & transitive interface closure
  fn collect_class_closure(
    start_ns : String,
    start_cl : GirClass,
  ) -> (Array[(String, String)], Array[(String, String)]) {
    let ancestors : Array[(String, String)] = []
    let ifaces_map : Map[String, (String, String)] = Map([])
    fn add_iface_rec(ins : String, iname : String) -> Unit {
      let ipkg = world.pkg_for_ns(ins)
      if !allowed_pkgs.contains(ipkg) {
        return
      }
      let max_v = world.max_ver_for_ns(ins)
      match world.interfaces.get(ins) {
        Some(im) =>
          match im.get(iname) {
            Some(iface) => {
              if !version_allowed(iface.version, max_v) {
                return
              }
              if iface.deprecated && world.skip_deprecated_for(ins, iface.name) {
                return
              }
              let mname = sanitize_type_name(iface.name)
              let key = "\{ipkg}.\{mname}"
              if ifaces_map.contains(key) {
                return
              }
              ifaces_map.set(key, (ipkg, mname))
              for pre in iface.prerequisites {
                let (pns, pname) = split_qname(ins, pre)
                // Prerequisite might be another interface or a class
                match world.interfaces.get(pns) {
                  Some(pim) =>
                    if pim.contains(pname) {
                      add_iface_rec(pns, pname)
                    }
                  None => ()
                }
              }
            }
            None => ()
          }
        None => ()
      }
    }
    for impl_n in start_cl.implements {
      let (ins, iname) = split_qname(start_ns, impl_n)
      add_iface_rec(ins, iname)
    }
    let mut cur_ns_walk = start_ns
    let mut parent_ref = start_cl.parent
    let mut steps = 0
    while !parent_ref.is_empty() && steps < 32 {
      let (pns, pname) = split_qname(cur_ns_walk, parent_ref)
      let ppkg = world.pkg_for_ns(pns)
      if !allowed_pkgs.contains(ppkg) {
        break
      }
      match world.classes.get(pns) {
        Some(cm) =>
          match cm.get(pname) {
            Some(pcl) => {
              let max_v = world.max_ver_for_ns(pns)
              if !version_allowed(pcl.version, max_v) {
                break
              }
              if !(pcl.deprecated && world.skip_deprecated_for(pns, pcl.name)) {
                ancestors.push((ppkg, sanitize_type_name(pcl.name)))
                for impl_n in pcl.implements {
                  let (ins, iname) = split_qname(pns, impl_n)
                  add_iface_rec(ins, iname)
                }
              }
              cur_ns_walk = pns
              parent_ref = pcl.parent
              steps += 1
            }
            None => break
          }
        None => break
      }
    }
    let iface_keys : Array[String] = []
    for k, _ in ifaces_map {
      iface_keys.push(k)
    }
    iface_keys.sort()
    let ifaces : Array[(String, String)] = []
    for k in iface_keys {
      ifaces.push(ifaces_map.get(k).unwrap())
    }
    (ancestors, ifaces)
  }

  // Interfaces (treated as GObject traits + wrapper structs)
  for iface in ns.interfaces {
    if !version_allowed(iface.version, cfg.max_version) ||
      (
        cfg.skip_deprecated &&
        iface.deprecated &&
        !cfg.allowlist.contains(iface.name)
      ) ||
      cfg.skiplist.contains(iface.name) ||
      !allowed_type_name(cfg, iface.name) {
      continue
    }
    let mbt_name = sanitize_type_name(iface.name)
    let meths : Array[ResolvedCallable] = []
    let async_meths : Array[ResolvedAsyncMethod] = []
    let fns : Array[ResolvedCallable] = []
    let sigs : Array[ResolvedSignal] = []
    let skips : Array[String] = []
    let seen : Map[String, Bool] = Map([])
    let by_name : Map[String, GirCallable] = Map([])
    for m in iface.methods {
      by_name.set(m.name, m)
    }
    for m in iface.methods {
      match
        resolve_callable(
          world,
          cfg,
          ns.name,
          iface.name,
          m,
          allowed_pkgs,
          true,
          None,
          "",
          is_interface_method=true,
        ) {
        Ok(rc) =>
          if !seen.contains(rc.mbt_name) {
            seen.set(rc.mbt_name, true)
            record_callable_imports(used_pkgs, rc)
            meths.push(rc)
          }
        Err(reason) => skips.push("\{iface.name}::\{m.name}: \{reason}")
      }
    }
    for m in iface.methods {
      match
        resolve_async_pair(
          world,
          cfg,
          ns.name,
          iface.name,
          m,
          by_name,
          allowed_pkgs,
        ) {
        Ok(am) =>
          if !seen.contains(am.mbt_name) {
            seen.set(am.mbt_name, true)
            for p in am.params {
              record_pub_import(used_pkgs, p.ty)
            }
            record_pub_import(used_pkgs, am.ret_ty)
            async_meths.push(am)
          }
        Err(_) => ()
      }
    }
    for f in iface.functions {
      match
        resolve_callable(
          world,
          cfg,
          ns.name,
          iface.name,
          f,
          allowed_pkgs,
          true,
          None,
          "",
        ) {
        Ok(rc) =>
          if !seen.contains(rc.mbt_name) {
            seen.set(rc.mbt_name, true)
            record_callable_imports(used_pkgs, rc)
            fns.push(rc)
          }
        Err(reason) => skips.push("\{iface.name}::\{f.name}: \{reason}")
      }
    }
    for s in iface.signals {
      match resolve_signal(world, cfg, ns.name, iface.name, s, allowed_pkgs) {
        Ok(rs) =>
          if !seen.contains(rs.mbt_name) {
            seen.set(rs.mbt_name, true)
            for p in rs.params {
              record_import(used_pkgs, p.ty)
            }
            record_import(used_pkgs, rs.ret_ty)
            sigs.push(rs)
          }
        Err(reason) => skips.push("\{iface.name} signal \{s.name}: \{reason}")
      }
    }
    let meths = finalize_methods(
      cfg,
      iface.name,
      true,
      meths,
      async_meths,
      seen,
    )
    out_classes.push({
      pkg: cfg.pkg,
      name: mbt_name,
      c_type: iface.c_type,
      get_type_fn: iface.glib_get_type,
      is_interface: true,
      is_abstract: true,
      doc: iface.doc,
      ancestors: [],
      interfaces: [],
      constructors: [],
      methods: meths,
      async_methods: async_meths,
      functions: fns,
      signals: sigs,
      skips,
    })
  }

  // Classes (GObject vs fundamental boxed)
  for cl in ns.classes {
    if !version_allowed(cl.version, cfg.max_version) ||
      (
        cfg.skip_deprecated &&
        cl.deprecated &&
        !cfg.allowlist.contains(cl.name) &&
        !cfg.keep.contains(cl.name)
      ) ||
      cfg.skiplist.contains(cl.name) ||
      !allowed_type_name(cfg, cl.name) {
      continue
    }
    let mbt_name = sanitize_type_name(cl.name)
    if world.is_gobject_class(ns.name, cl.name) {
      let (ancestors, ifaces) = collect_class_closure(ns.name, cl)
      for anc in ancestors {
        used_pkgs.set(anc.0, true)
      }
      for ifc in ifaces {
        used_pkgs.set(ifc.0, true)
      }
      let ctors : Array[ResolvedCallable] = []
      let meths : Array[ResolvedCallable] = []
      let async_meths : Array[ResolvedAsyncMethod] = []
      let fns : Array[ResolvedCallable] = []
      let sigs : Array[ResolvedSignal] = []
      let skips : Array[String] = []
      let seen : Map[String, Bool] = Map([])
      let self_ty = TGObject(cfg.pkg, mbt_name)
      let by_name : Map[String, GirCallable] = Map([])
      for m in cl.methods {
        by_name.set(m.name, m)
      }
      for c in cl.constructors {
        match
          resolve_callable(
            world,
            cfg,
            ns.name,
            cl.name,
            c,
            allowed_pkgs,
            true,
            Some(self_ty),
            "",
          ) {
          Ok(rc) =>
            if !seen.contains(rc.mbt_name) {
              seen.set(rc.mbt_name, true)
              record_callable_imports(used_pkgs, rc)
              ctors.push(rc)
            }
          Err(reason) => skips.push("\{cl.name}::\{c.name}: \{reason}")
        }
      }
      for m in cl.methods {
        match
          resolve_callable(
            world,
            cfg,
            ns.name,
            cl.name,
            m,
            allowed_pkgs,
            true,
            None,
            "",
          ) {
          Ok(rc) =>
            if !seen.contains(rc.mbt_name) {
              seen.set(rc.mbt_name, true)
              record_callable_imports(used_pkgs, rc)
              meths.push(rc)
            }
          Err(reason) => skips.push("\{cl.name}::\{m.name}: \{reason}")
        }
      }
      for m in cl.methods {
        match
          resolve_async_pair(
            world,
            cfg,
            ns.name,
            cl.name,
            m,
            by_name,
            allowed_pkgs,
          ) {
          Ok(am) =>
            if !seen.contains(am.mbt_name) {
              seen.set(am.mbt_name, true)
              for p in am.params {
                record_pub_import(used_pkgs, p.ty)
              }
              record_pub_import(used_pkgs, am.ret_ty)
              async_meths.push(am)
            }
          Err(_) => ()
        }
      }
      for f in cl.functions {
        match
          resolve_callable(
            world,
            cfg,
            ns.name,
            cl.name,
            f,
            allowed_pkgs,
            true,
            None,
            "",
          ) {
          Ok(rc) =>
            if !seen.contains(rc.mbt_name) {
              seen.set(rc.mbt_name, true)
              record_callable_imports(used_pkgs, rc)
              fns.push(rc)
            }
          Err(reason) => skips.push("\{cl.name}::\{f.name}: \{reason}")
        }
      }
      for s in cl.signals {
        match resolve_signal(world, cfg, ns.name, cl.name, s, allowed_pkgs) {
          Ok(rs) =>
            if !seen.contains(rs.mbt_name) {
              seen.set(rs.mbt_name, true)
              for p in rs.params {
                record_import(used_pkgs, p.ty)
              }
              record_import(used_pkgs, rs.ret_ty)
              sigs.push(rs)
            }
          Err(reason) => skips.push("\{cl.name} signal \{s.name}: \{reason}")
        }
      }
      let meths = finalize_methods(cfg, cl.name, true, meths, async_meths, seen)
      out_classes.push({
        pkg: cfg.pkg,
        name: mbt_name,
        c_type: cl.c_type,
        get_type_fn: cl.glib_get_type,
        is_interface: false,
        is_abstract: cl.is_abstract,
        doc: cl.doc,
        ancestors,
        interfaces: ifaces,
        constructors: ctors,
        methods: meths,
        async_methods: async_meths,
        functions: fns,
        signals: sigs,
        skips,
      })
    } else {
      // Fundamental non-GObject class -> BoxedHandle if ref/unref exist
      let (gt, rfn, ufn) = world.fundamental_ref_unref(ns.name, cl.name)
      if rfn.is_empty() || ufn.is_empty() {
        top_skips.push("fundamental class \{cl.name}: no ref/unref")
        continue
      }
      let f_ancestors : Array[(String, String)] = []
      let mut parent_fund : (String, String)? = None
      let mut f_cur_ns = ns.name
      let mut f_par_ref = cl.parent
      let mut f_steps = 0
      while !f_par_ref.is_empty() && f_steps < 16 {
        let (pns, pname) = split_qname(f_cur_ns, f_par_ref)
        let ppkg = world.pkg_for_ns(pns)
        if !allowed_pkgs.contains(ppkg) {
          break
        }
        match world.classes.get(pns) {
          Some(cm) =>
            match cm.get(pname) {
              Some(pcl) => {
                let psan = sanitize_type_name(pcl.name)
                if f_steps == 0 {
                  parent_fund = Some((ppkg, psan))
                }
                f_ancestors.push((ppkg, psan))
                used_pkgs.set(ppkg, true)
                f_cur_ns = pns
                f_par_ref = pcl.parent
                f_steps += 1
              }
              None => break
            }
          None => break
        }
      }
      let mut has_subtypes = false
      for other_cl in ns.classes {
        if !other_cl.parent.is_empty() {
          let (opns, opname) = split_qname(ns.name, other_cl.parent)
          if opns == ns.name && opname == cl.name {
            has_subtypes = true
            break
          }
        }
      }
      let ctors : Array[ResolvedCallable] = []
      let meths : Array[ResolvedCallable] = []
      let fns : Array[ResolvedCallable] = []
      let skips : Array[String] = []
      let seen : Map[String, Bool] = Map([])
      seen.set("from_boxed", true)
      seen.set("as_boxed", true)
      if !gt.is_empty() {
        seen.set("static_gtype", true)
      }
      if has_subtypes || parent_fund is Some(_) {
        seen.set("cast", true)
        seen.set("as_\{cfg.pkg.to_lower()}_\{to_snake_case(mbt_name)}", true)
        for anc in f_ancestors {
          seen.set("as_\{anc.0.to_lower()}_\{to_snake_case(anc.1)}", true)
        }
      }
      for c in cl.constructors {
        match
          resolve_callable(
            world,
            cfg,
            ns.name,
            cl.name,
            c,
            allowed_pkgs,
            false,
            None,
            "",
          ) {
          Ok(rc) =>
            if !seen.contains(rc.mbt_name) {
              seen.set(rc.mbt_name, true)
              record_callable_imports(used_pkgs, rc)
              ctors.push(rc)
            }
          Err(reason) => skips.push("\{cl.name}::\{c.name}: \{reason}")
        }
      }
      for m in cl.methods {
        if (m.name == "ref" || m.name == "unref" || m.name == "free") &&
          m.params.is_empty() {
          continue
        }
        match
          resolve_callable(
            world,
            cfg,
            ns.name,
            cl.name,
            m,
            allowed_pkgs,
            false,
            None,
            rfn,
          ) {
          Ok(rc) =>
            if !seen.contains(rc.mbt_name) {
              seen.set(rc.mbt_name, true)
              record_callable_imports(used_pkgs, rc)
              meths.push(rc)
            }
          Err(reason) => skips.push("\{cl.name}::\{m.name}: \{reason}")
        }
      }
      for f in cl.functions {
        match
          resolve_callable(
            world,
            cfg,
            ns.name,
            cl.name,
            f,
            allowed_pkgs,
            false,
            None,
            "",
          ) {
          Ok(rc) =>
            if !seen.contains(rc.mbt_name) {
              seen.set(rc.mbt_name, true)
              record_callable_imports(used_pkgs, rc)
              fns.push(rc)
            }
          Err(reason) => skips.push("\{cl.name}::\{f.name}: \{reason}")
        }
      }
      let meths = finalize_methods(cfg, cl.name, false, meths, [], seen)
      out_records.push({
        pkg: cfg.pkg,
        name: mbt_name,
        c_type: cl.c_type,
        get_type_fn: gt,
        copy_fn: rfn,
        free_fn: ufn,
        is_fundamental: true,
        struct_size: 0,
        parent_fundamental: parent_fund,
        ancestors: f_ancestors,
        has_subtypes,
        doc: cl.doc,
        fields: [],
        constructors: ctors,
        methods: meths,
        functions: fns,
        skips,
      })
    }
  }

  // Boxed Records
  for rec in ns.records {
    if !rec.glib_is_gtype_struct_for.is_empty() ||
      (
        rec.disguised &&
        (rec.glib_get_type.is_empty() || rec.glib_get_type == "intern")
      ) {
      continue
    }
    if !version_allowed(rec.version, cfg.max_version) ||
      (
        cfg.skip_deprecated &&
        rec.deprecated &&
        !cfg.allowlist.contains(rec.name)
      ) ||
      cfg.skiplist.contains(rec.name) ||
      !allowed_type_name(cfg, rec.name) {
      continue
    }
    let (gt, cfn, ffn) = match resolve_record_ops(world, ns.name, rec) {
      Some(ops) => ops
      None => {
        if !rec.constructors.is_empty() ||
          !rec.methods.is_empty() ||
          !rec.functions.is_empty() {
          top_skips.push("record \{rec.name}: no GType or copy/free")
        }
        continue
      }
    }
    let rec_sz = match record_c_layout(world, ns.name, rec, 0) {
      Some((sz, _)) => sz
      None => 0
    }
    let mbt_name = sanitize_type_name(rec.name)
    let rfields : Array[ResolvedRecordField] = []
    // Extract primitive fields for boxed structs that declare them (e.g. Gdk.RGBA, Gdk.Rectangle)
    let mut all_prim_fields = !rec.fields.is_empty() && !rec.opaque_flag
    for fld in rec.fields {
      if fld.is_private {
        all_prim_fields = false
        break
      }
      match resolve_type(world, ns.name, fld.type_ref, allowed_pkgs, 0) {
        Ok(TI8)
        | Ok(TI16)
        | Ok(TI32)
        | Ok(TI64)
        | Ok(TU8)
        | Ok(TU16)
        | Ok(TU32)
        | Ok(TU64)
        | Ok(TF32)
        | Ok(TF64)
        | Ok(TBool) =>
          match resolve_type(world, ns.name, fld.type_ref, allowed_pkgs, 0) {
            Ok(fty) =>
              rfields.push({
                name: to_snake_case(fld.name),
                ty: fty,
                c_type: fld.type_ref.c_type,
                writable: fld.writable,
              })
            Err(_) => {
              all_prim_fields = false
              break
            }
          }
        _ => {
          all_prim_fields = false
          break
        }
      }
    }
    if !all_prim_fields {
      rfields.clear()
    }
    let ctors : Array[ResolvedCallable] = []
    let meths : Array[ResolvedCallable] = []
    let fns : Array[ResolvedCallable] = []
    let skips : Array[String] = []
    let seen : Map[String, Bool] = Map([])
    seen.set("from_boxed", true)
    seen.set("as_boxed", true)
    if !gt.is_empty() {
      seen.set("static_gtype", true)
    }
    for fld in rfields {
      seen.set(fld.name, true)
      if fld.writable {
        seen.set("set_" + fld.name, true)
      }
    }
    for c in rec.constructors {
      match
        resolve_callable(
          world,
          cfg,
          ns.name,
          rec.name,
          c,
          allowed_pkgs,
          false,
          None,
          "",
        ) {
        Ok(rc) =>
          if !seen.contains(rc.mbt_name) {
            seen.set(rc.mbt_name, true)
            record_callable_imports(used_pkgs, rc)
            ctors.push(rc)
          }
        Err(reason) => skips.push("\{rec.name}::\{c.name}: \{reason}")
      }
    }
    for m in rec.methods {
      if (m.name == "ref" || m.name == "unref" || m.name == "free") &&
        m.params.is_empty() {
        continue
      }
      match
        resolve_callable(
          world,
          cfg,
          ns.name,
          rec.name,
          m,
          allowed_pkgs,
          false,
          None,
          cfn,
        ) {
        Ok(rc) =>
          if !seen.contains(rc.mbt_name) {
            seen.set(rc.mbt_name, true)
            record_callable_imports(used_pkgs, rc)
            meths.push(rc)
          }
        Err(reason) => skips.push("\{rec.name}::\{m.name}: \{reason}")
      }
    }
    for f in rec.functions {
      match
        resolve_callable(
          world,
          cfg,
          ns.name,
          rec.name,
          f,
          allowed_pkgs,
          false,
          None,
          "",
        ) {
        Ok(rc) =>
          if !seen.contains(rc.mbt_name) {
            seen.set(rc.mbt_name, true)
            record_callable_imports(used_pkgs, rc)
            fns.push(rc)
          }
        Err(reason) => skips.push("\{rec.name}::\{f.name}: \{reason}")
      }
    }
    let meths = finalize_methods(cfg, rec.name, false, meths, [], seen)
    out_records.push({
      pkg: cfg.pkg,
      name: mbt_name,
      c_type: rec.c_type,
      get_type_fn: gt,
      copy_fn: cfn,
      free_fn: ffn,
      is_fundamental: false,
      struct_size: rec_sz,
      parent_fundamental: None,
      ancestors: [],
      has_subtypes: false,
      doc: rec.doc,
      fields: rfields,
      constructors: ctors,
      methods: meths,
      functions: fns,
      skips,
    })
  }

  // Top-level constants (primitive Int/UInt/Double/Bool/String)
  let seen_consts : Map[String, Bool] = Map([])
  for cn in ns.constants {
    if !version_allowed(cn.version, cfg.max_version) ||
      (cfg.skip_deprecated && cn.deprecated && !cfg.allowlist.contains(cn.name)) ||
      cfg.skiplist.contains(cn.name) ||
      !allowed_type_name(cfg, cn.name) {
      continue
    }
    if cn.value.is_empty() {
      continue
    }
    let cname = to_upper_snake(cn.name)
    if seen_consts.contains(cname) {
      continue
    }
    match resolve_type(world, ns.name, cn.type_ref, allowed_pkgs, 0) {
      Ok(TString(_)) => {
        seen_consts.set(cname, true)
        out_constants.push({
          mbt_name: cname,
          ty: TString(false),
          raw_value: cn.value,
          doc: cn.doc,
        })
      }
      Ok(TI32) =>
        match parse_int64_str(cn.value) {
          Some(v) if v >= -2147483648L && v <= 2147483647L => {
            seen_consts.set(cname, true)
            out_constants.push({
              mbt_name: cname,
              ty: TI32,
              raw_value: v.to_string(),
              doc: cn.doc,
            })
          }
          _ => ()
        }
      Ok(TU32) =>
        match parse_int64_str(cn.value) {
          Some(v) if v >= 0L && v <= 4294967295L => {
            seen_consts.set(cname, true)
            out_constants.push({
              mbt_name: cname,
              ty: TU32,
              raw_value: v.to_string(),
              doc: cn.doc,
            })
          }
          _ => ()
        }
      Ok(TI64) =>
        match parse_int64_str(cn.value) {
          Some(v) => {
            seen_consts.set(cname, true)
            out_constants.push({
              mbt_name: cname,
              ty: TI64,
              raw_value: v.to_string(),
              doc: cn.doc,
            })
          }
          _ => ()
        }
      Ok(TBool) =>
        if cn.value == "true" || cn.value == "false" {
          seen_consts.set(cname, true)
          out_constants.push({
            mbt_name: cname,
            ty: TBool,
            raw_value: cn.value,
            doc: cn.doc,
          })
        }
      _ => ()
    }
  }

  // Top-level functions
  let seen_top_fns : Map[String, Bool] = Map([])
  for f in ns.functions {
    match
      resolve_callable(
        world,
        cfg,
        ns.name,
        ns.name,
        f,
        allowed_pkgs,
        false,
        None,
        "",
      ) {
      Ok(rc) =>
        if !seen_top_fns.contains(rc.mbt_name) {
          seen_top_fns.set(rc.mbt_name, true)
          record_callable_imports(used_pkgs, rc)
          out_functions.push(rc)
        }
      Err(reason) => top_skips.push("\{f.name}: \{reason}")
    }
  }

  // Deterministic sort of imports (exclude self)
  used_pkgs.remove(cfg.pkg)
  let imports : Array[String] = []
  for p, _ in used_pkgs {
    imports.push(p)
  }
  imports.sort()

  Ok({
    cfg,
    ns_name: ns.name,
    imports,
    classes: out_classes,
    records: out_records,
    enums: out_enums,
    constants: out_constants,
    functions: out_functions,
    skips: top_skips,
  })
}
