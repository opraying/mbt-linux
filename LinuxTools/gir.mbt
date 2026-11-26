///|
/// Structured IR parsed from a GIR XML 1.2 file.
///
/// Only the elements and attributes needed for C/MoonBit FFI emission are
/// extracted, keeping memory compact even for `Gtk-4.0.gir` (~6 MB).

///|
pub struct GirInclude {
  name : String
  version : String
}

///|
pub struct GirTypeRef {
  name : String
  c_type : String
  is_array : Bool
  array_len_param : Int32?
  zero_terminated : Bool
  fixed_size : Int32?
  elem : GirTypeRef?
}

///|
pub struct GirParam {
  name : String
  type_ref : GirTypeRef
  direction : String
  transfer : String
  nullable : Bool
  optional : Bool
  caller_allocates : Bool
  scope : String
  closure : Int32?
  destroy : Int32?
}

///|
pub struct GirReturn {
  type_ref : GirTypeRef
  transfer : String
  nullable : Bool
  doc : String
}

///|
pub struct GirCallable {
  kind : String // "constructor" | "method" | "function" | "callback"
  name : String
  c_identifier : String
  version : String
  deprecated : Bool
  introspectable : Bool
  throws : Bool
  shadowed_by : String
  moved_to : String
  finish_func : String
  doc : String
  instance_transfer : String
  params : Array[GirParam]
  ret : GirReturn
}

///|
pub struct GirSignal {
  name : String
  version : String
  deprecated : Bool
  detailed : Bool
  doc : String
  params : Array[GirParam]
  ret : GirReturn
}

///|
pub struct GirField {
  name : String
  type_ref : GirTypeRef
  writable : Bool
  is_private : Bool
  has_bits : Bool
  is_callback : Bool
  doc : String
}

///|
pub struct GirUnion {
  fields : Array[GirField]
  subrecords : Array[Array[GirField]]
}

///|
pub struct GirClass {
  name : String
  c_type : String
  c_symbol_prefix : String
  parent : String
  glib_type_name : String
  glib_get_type : String
  glib_ref_func : String
  glib_unref_func : String
  fundamental : Bool
  is_abstract : Bool
  version : String
  deprecated : Bool
  doc : String
  implements : Array[String]
  constructors : Array[GirCallable]
  methods : Array[GirCallable]
  functions : Array[GirCallable]
  signals : Array[GirSignal]
}

///|
pub struct GirInterface {
  name : String
  c_type : String
  c_symbol_prefix : String
  glib_type_name : String
  glib_get_type : String
  version : String
  deprecated : Bool
  doc : String
  prerequisites : Array[String]
  methods : Array[GirCallable]
  functions : Array[GirCallable]
  signals : Array[GirSignal]
}

///|
pub struct GirRecord {
  name : String
  c_type : String
  c_symbol_prefix : String
  glib_type_name : String
  glib_get_type : String
  glib_is_gtype_struct_for : String
  disguised : Bool
  opaque_flag : Bool
  foreign : Bool
  version : String
  deprecated : Bool
  doc : String
  fields : Array[GirField]
  unions : Array[GirUnion]
  constructors : Array[GirCallable]
  methods : Array[GirCallable]
  functions : Array[GirCallable]
}

///|
pub struct GirEnumMember {
  name : String
  value : String
  c_identifier : String
  version : String
  deprecated : Bool
  doc : String
}

///|
pub struct GirEnum {
  name : String
  c_type : String
  glib_type_name : String
  glib_get_type : String
  is_bitfield : Bool
  version : String
  deprecated : Bool
  doc : String
  members : Array[GirEnumMember]
  functions : Array[GirCallable]
}

///|
pub struct GirConstant {
  name : String
  value : String
  c_type : String
  version : String
  deprecated : Bool
  doc : String
  type_ref : GirTypeRef
}

///|
pub struct GirAlias {
  name : String
  c_type : String
  version : String
  target : GirTypeRef
}

///|
pub struct GirNamespace {
  name : String
  version : String
  shared_library : String
  includes : Array[GirInclude]
  aliases : Array[GirAlias]
  classes : Array[GirClass]
  interfaces : Array[GirInterface]
  records : Array[GirRecord]
  enums : Array[GirEnum]
  constants : Array[GirConstant]
  functions : Array[GirCallable]
  callbacks : Array[GirCallable]
}

///|
fn empty_type_ref() -> GirTypeRef {
  {
    name: "none",
    c_type: "void",
    is_array: false,
    array_len_param: None,
    zero_terminated: false,
    fixed_size: None,
    elem: None,
  }
}

///|
fn parse_opt_int(s : String?) -> Int32? {
  match s {
    None => None
    Some(v) => {
      let t = v.trim()
      if t.is_empty() {
        return None
      }
      let neg = t.has_prefix("-")
      let start = if neg { 1 } else { 0 }
      if start >= t.length() {
        return None
      }
      let mut acc = 0
      for i = start; i < t.length(); i = i + 1 {
        let ch = t.code_unit_at(i).to_int().unsafe_to_char()
        guard ch is ('0'..<='9') else { return None }
        let d = ch.to_int() - '0'.to_int()
        if acc > (2147483647 - d) / 10 {
          return None
        }
        acc = acc * 10 + d
      }
      Some(if neg { -acc } else { acc })
    }
  }
}

///|
fn doc_text(node : XmlNode) -> String {
  match node.child("doc") {
    Some(d) => d.text.trim().to_owned()
    None => ""
  }
}

///|
fn parse_type_ref(node : XmlNode) -> GirTypeRef {
  match node.child("array") {
    Some(arr) => {
      let elem = match arr.child("type") {
        Some(t) => Some(parse_type_node(t))
        None => None
      }
      let zt = match arr.attr("zero-terminated") {
        Some(v) => v == "1" || v == "true"
        None => arr.attr("length") is None && arr.attr("fixed-size") is None
      }
      {
        name: arr.attr_or("name", ""),
        c_type: arr.attr_or("c:type", ""),
        is_array: true,
        array_len_param: parse_opt_int(arr.attr("length")),
        zero_terminated: zt,
        fixed_size: parse_opt_int(arr.attr("fixed-size")),
        elem,
      }
    }
    None =>
      match node.child("type") {
        Some(t) => parse_type_node(t)
        None =>
          match node.child("varargs") {
            Some(_) =>
              {
                name: "varargs",
                c_type: "...",
                is_array: false,
                array_len_param: None,
                zero_terminated: false,
                fixed_size: None,
                elem: None,
              }
            None => empty_type_ref()
          }
      }
  }
}

///|
fn parse_type_node(t : XmlNode) -> GirTypeRef {
  let elem = match t.child("type") {
    Some(inner) => Some(parse_type_node(inner))
    None => None
  }
  {
    name: t.attr_or("name", ""),
    c_type: t.attr_or("c:type", ""),
    is_array: false,
    array_len_param: None,
    zero_terminated: false,
    fixed_size: None,
    elem,
  }
}

///|
fn parse_param(node : XmlNode) -> GirParam {
  {
    name: node.attr_or("name", "arg"),
    type_ref: parse_type_ref(node),
    direction: node.attr_or("direction", "in"),
    transfer: node.attr_or("transfer-ownership", "none"),
    nullable: node.flag("nullable") || node.flag("allow-none"),
    optional: node.flag("optional"),
    caller_allocates: node.flag("caller-allocates"),
    scope: node.attr_or("scope", ""),
    closure: parse_opt_int(node.attr("closure")),
    destroy: parse_opt_int(node.attr("destroy")),
  }
}

///|
fn parse_return(node : XmlNode?) -> GirReturn {
  match node {
    None =>
      {
        type_ref: empty_type_ref(),
        transfer: "none",
        nullable: false,
        doc: "",
      }
    Some(r) =>
      {
        type_ref: parse_type_ref(r),
        transfer: r.attr_or("transfer-ownership", "none"),
        nullable: r.flag("nullable") || r.flag("allow-none"),
        doc: doc_text(r),
      }
  }
}

///|
fn parse_callable(node : XmlNode, kind : String) -> GirCallable {
  let mut inst_transfer = "none"
  let params : Array[GirParam] = []
  match node.child("parameters") {
    Some(ps) =>
      for c in ps.children {
        if c.name == "instance-parameter" {
          inst_transfer = c.attr_or("transfer-ownership", "none")
        } else if c.name == "parameter" {
          params.push(parse_param(c))
        }
      }
    None => ()
  }
  let introspectable = match node.attr("introspectable") {
    Some(v) => v != "0" && v != "false"
    None => true
  }
  {
    kind,
    name: node.attr_or("name", ""),
    c_identifier: node.attr_or("c:identifier", ""),
    version: node.attr_or("version", ""),
    deprecated: node.flag("deprecated"),
    introspectable,
    throws: node.flag("throws"),
    shadowed_by: node.attr_or("shadowed-by", ""),
    moved_to: node.attr_or("moved-to", ""),
    finish_func: node.attr_or("glib:finish-func", ""),
    doc: doc_text(node),
    instance_transfer: inst_transfer,
    params,
    ret: parse_return(node.child("return-value")),
  }
}

///|
fn parse_signal(node : XmlNode) -> GirSignal {
  let params : Array[GirParam] = []
  match node.child("parameters") {
    Some(ps) =>
      for c in ps.children_named("parameter") {
        params.push(parse_param(c))
      }
    None => ()
  }
  {
    name: node.attr_or("name", ""),
    version: node.attr_or("version", ""),
    deprecated: node.flag("deprecated"),
    detailed: node.flag("detailed"),
    doc: doc_text(node),
    params,
    ret: parse_return(node.child("return-value")),
  }
}

///|
fn parse_enum(node : XmlNode, is_bitfield : Bool) -> GirEnum {
  let members : Array[GirEnumMember] = []
  let functions : Array[GirCallable] = []
  for c in node.children {
    if c.name == "member" {
      members.push({
        name: c.attr_or("name", ""),
        value: c.attr_or("value", "0"),
        c_identifier: c.attr_or("c:identifier", ""),
        version: c.attr_or("version", ""),
        deprecated: c.flag("deprecated"),
        doc: doc_text(c),
      })
    } else if c.name == "function" {
      functions.push(parse_callable(c, "function"))
    }
  }
  {
    name: node.attr_or("name", ""),
    c_type: node.attr_or("c:type", ""),
    glib_type_name: node.attr_or("glib:type-name", ""),
    glib_get_type: node.attr_or("glib:get-type", ""),
    is_bitfield,
    version: node.attr_or("version", ""),
    deprecated: node.flag("deprecated"),
    doc: doc_text(node),
    members,
    functions,
  }
}

///|
/// Build a `GirNamespace` from a parsed GIR `<repository>` root `XmlNode`.
pub fn parse_gir(root : XmlNode) -> Result[GirNamespace, String] {
  if root.name != "repository" {
    return Err("expected <repository>, got <\{root.name}>")
  }
  let includes : Array[GirInclude] = []
  for inc in root.children_named("include") {
    includes.push({
      name: inc.attr_or("name", ""),
      version: inc.attr_or("version", ""),
    })
  }
  let ns_node = match root.child("namespace") {
    Some(n) => n
    None => return Err("missing <namespace> in GIR repository")
  }
  let aliases : Array[GirAlias] = []
  let classes : Array[GirClass] = []
  let interfaces : Array[GirInterface] = []
  let records : Array[GirRecord] = []
  let enums : Array[GirEnum] = []
  let constants : Array[GirConstant] = []
  let functions : Array[GirCallable] = []
  let callbacks : Array[GirCallable] = []
  for c in ns_node.children {
    if c.name == "alias" {
      aliases.push({
        name: c.attr_or("name", ""),
        c_type: c.attr_or("c:type", ""),
        version: c.attr_or("version", ""),
        target: parse_type_ref(c),
      })
    } else if c.name == "class" {
      let implements : Array[String] = []
      let constructors : Array[GirCallable] = []
      let methods : Array[GirCallable] = []
      let fns : Array[GirCallable] = []
      let signals : Array[GirSignal] = []
      for sub in c.children {
        if sub.name == "implements" {
          let n = sub.attr_or("name", "")
          if !n.is_empty() {
            implements.push(n)
          }
        } else if sub.name == "constructor" {
          constructors.push(parse_callable(sub, "constructor"))
        } else if sub.name == "method" {
          methods.push(parse_callable(sub, "method"))
        } else if sub.name == "function" {
          fns.push(parse_callable(sub, "function"))
        } else if sub.name == "glib:signal" {
          signals.push(parse_signal(sub))
        }
      }
      classes.push({
        name: c.attr_or("name", ""),
        c_type: c.attr_or("c:type", ""),
        c_symbol_prefix: c.attr_or("c:symbol-prefix", ""),
        parent: c.attr_or("parent", ""),
        glib_type_name: c.attr_or("glib:type-name", ""),
        glib_get_type: c.attr_or("glib:get-type", ""),
        glib_ref_func: c.attr_or("glib:ref-func", ""),
        glib_unref_func: c.attr_or("glib:unref-func", ""),
        fundamental: c.flag("glib:fundamental"),
        is_abstract: c.flag("abstract"),
        version: c.attr_or("version", ""),
        deprecated: c.flag("deprecated"),
        doc: doc_text(c),
        implements,
        constructors,
        methods,
        functions: fns,
        signals,
      })
    } else if c.name == "interface" {
      let prereqs : Array[String] = []
      let methods : Array[GirCallable] = []
      let fns : Array[GirCallable] = []
      let signals : Array[GirSignal] = []
      for sub in c.children {
        if sub.name == "prerequisite" {
          let n = sub.attr_or("name", "")
          if !n.is_empty() {
            prereqs.push(n)
          }
        } else if sub.name == "method" {
          methods.push(parse_callable(sub, "method"))
        } else if sub.name == "function" {
          fns.push(parse_callable(sub, "function"))
        } else if sub.name == "glib:signal" {
          signals.push(parse_signal(sub))
        }
      }
      interfaces.push({
        name: c.attr_or("name", ""),
        c_type: c.attr_or("c:type", ""),
        c_symbol_prefix: c.attr_or("c:symbol-prefix", ""),
        glib_type_name: c.attr_or("glib:type-name", ""),
        glib_get_type: c.attr_or("glib:get-type", ""),
        version: c.attr_or("version", ""),
        deprecated: c.flag("deprecated"),
        doc: doc_text(c),
        prerequisites: prereqs,
        methods,
        functions: fns,
        signals,
      })
    } else if c.name == "record" {
      let fields : Array[GirField] = []
      let unions : Array[GirUnion] = []
      let constructors : Array[GirCallable] = []
      let methods : Array[GirCallable] = []
      let fns : Array[GirCallable] = []
      fn parse_field_node(sub : XmlNode) -> GirField {
        {
          name: sub.attr_or("name", ""),
          type_ref: parse_type_ref(sub),
          writable: sub.flag("writable"),
          is_private: sub.flag("private"),
          has_bits: !sub.attr_or("bits", "").is_empty(),
          is_callback: sub.child("callback") is Some(_),
          doc: doc_text(sub),
        }
      }
      for sub in c.children {
        if sub.name == "field" {
          fields.push(parse_field_node(sub))
        } else if sub.name == "union" {
          let ufields : Array[GirField] = []
          let usubs : Array[Array[GirField]] = []
          for u in sub.children {
            if u.name == "field" {
              ufields.push(parse_field_node(u))
            } else if u.name == "record" {
              let sf : Array[GirField] = []
              for rf in u.children {
                if rf.name == "field" {
                  sf.push(parse_field_node(rf))
                }
              }
              usubs.push(sf)
            }
          }
          unions.push({ fields: ufields, subrecords: usubs, })
        } else if sub.name == "constructor" {
          constructors.push(parse_callable(sub, "constructor"))
        } else if sub.name == "method" {
          methods.push(parse_callable(sub, "method"))
        } else if sub.name == "function" {
          fns.push(parse_callable(sub, "function"))
        }
      }
      records.push({
        name: c.attr_or("name", ""),
        c_type: c.attr_or("c:type", ""),
        c_symbol_prefix: c.attr_or("c:symbol-prefix", ""),
        glib_type_name: c.attr_or("glib:type-name", ""),
        glib_get_type: c.attr_or("glib:get-type", ""),
        glib_is_gtype_struct_for: c.attr_or("glib:is-gtype-struct-for", ""),
        disguised: c.flag("disguised"),
        opaque_flag: c.flag("opaque"),
        foreign: c.flag("foreign"),
        version: c.attr_or("version", ""),
        deprecated: c.flag("deprecated"),
        doc: doc_text(c),
        fields,
        unions,
        constructors,
        methods,
        functions: fns,
      })
    } else if c.name == "enumeration" {
      enums.push(parse_enum(c, false))
    } else if c.name == "bitfield" {
      enums.push(parse_enum(c, true))
    } else if c.name == "constant" {
      constants.push({
        name: c.attr_or("name", ""),
        value: c.attr_or("value", ""),
        c_type: c.attr_or("c:type", ""),
        version: c.attr_or("version", ""),
        deprecated: c.flag("deprecated"),
        doc: doc_text(c),
        type_ref: parse_type_ref(c),
      })
    } else if c.name == "function" {
      functions.push(parse_callable(c, "function"))
    } else if c.name == "callback" {
      callbacks.push(parse_callable(c, "callback"))
    }
  }
  Ok({
    name: ns_node.attr_or("name", ""),
    version: ns_node.attr_or("version", ""),
    shared_library: ns_node.attr_or("shared-library", ""),
    includes,
    aliases,
    classes,
    interfaces,
    records,
    enums,
    constants,
    functions,
    callbacks,
  })
}
