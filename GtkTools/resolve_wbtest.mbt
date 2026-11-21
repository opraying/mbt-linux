///|
test "resolve: GObject class inheritance, boxed records, max_version filter" {
  let glib_src =
    #|<?xml version="1.0"?>
    #|<repository version="1.2">
    #|  <namespace name="GLib" version="2.0" shared-library="libglib-2.0.so.0">
    #|    <record name="Bytes" opaque="1" glib:get-type="g_bytes_get_type">
    #|      <method name="ref" c:identifier="g_bytes_ref"><return-value transfer-ownership="full"><type name="Bytes" c:type="GBytes*"/></return-value></method>
    #|      <method name="unref" c:identifier="g_bytes_unref"><return-value transfer-ownership="none"><type name="none"/></return-value></method>
    #|      <method name="get_size" c:identifier="g_bytes_get_size"><return-value transfer-ownership="none"><type name="gsize"/></return-value></method>
    #|    </record>
    #|  </namespace>
    #|</repository>
  let gobj_src =
    #|<?xml version="1.0"?>
    #|<repository version="1.2">
    #|  <namespace name="GObject" version="2.0" shared-library="libgobject-2.0.so.0">
    #|    <class name="Object" glib:type-name="GObject" glib:get-type="g_object_get_type">
    #|      <method name="is_floating" c:identifier="g_object_is_floating"><return-value transfer-ownership="none"><type name="gboolean"/></return-value></method>
    #|    </class>
    #|  </namespace>
    #|</repository>
  let gtk_src =
    #|<?xml version="1.0"?>
    #|<repository version="1.2">
    #|  <include name="GObject" version="2.0"/>
    #|  <namespace name="Gtk" version="4.0" shared-library="libgtk-4.so.1">
    #|    <class name="Widget" parent="GObject.Object" glib:type-name="GtkWidget" glib:get-type="gtk_widget_get_type">
    #|      <method name="show" c:identifier="gtk_widget_show"><return-value transfer-ownership="none"><type name="none"/></return-value></method>
    #|      <method name="new_418" c:identifier="gtk_widget_new_418" version="4.18"><return-value transfer-ownership="none"><type name="none"/></return-value></method>
    #|    </class>
    #|    <class name="Button" parent="Widget" glib:type-name="GtkButton" glib:get-type="gtk_button_get_type">
    #|      <constructor name="new_with_label" c:identifier="gtk_button_new_with_label">
    #|        <return-value transfer-ownership="none"><type name="Widget" c:type="GtkWidget*"/></return-value>
    #|        <parameters><parameter name="label" transfer-ownership="none"><type name="utf8"/></parameter></parameters>
    #|      </constructor>
    #|    </class>
    #|  </namespace>
    #|</repository>
  let glib_ns = parse_gir(parse_xml(@utf8.encode(glib_src)).unwrap()).unwrap()
  let gobj_ns = parse_gir(parse_xml(@utf8.encode(gobj_src)).unwrap()).unwrap()
  let gtk_ns = parse_gir(parse_xml(@utf8.encode(gtk_src)).unwrap()).unwrap()
  let cfg_gtk = empty_config("Gtk")
  cfg_gtk.max_version = "4.14"
  cfg_gtk.required_crates.push("GObject")
  let world : GirWorld = {
    configs: Map([("Gtk", cfg_gtk)]),
    ns_to_pkg: Map([("GLib", "GLib"), ("GObject", "GObject"), ("Gtk", "Gtk")]),
    pkg_to_ns: Map([("GLib", "GLib"), ("GObject", "GObject"), ("Gtk", "Gtk")]),
    namespaces: Map([("GLib", glib_ns), ("GObject", gobj_ns), ("Gtk", gtk_ns)]),
    aliases: Map([]),
    classes: Map([
      ("GObject", Map([("Object", gobj_ns.classes[0])])),
      ("Gtk", Map([("Widget", gtk_ns.classes[0]), ("Button", gtk_ns.classes[1])])),
    ]),
    interfaces: Map([]),
    records: Map([("GLib", Map([("Bytes", glib_ns.records[0])]))]),
    enums: Map([]),
    callbacks: Map([]),
  }
  let res = resolve_package(world, cfg_gtk).unwrap()
  assert_eq(res.classes.length(), 2)
  let widget = res.classes[0]
  assert_eq(widget.methods.length(), 1)
  assert_eq(widget.methods[0].mbt_name, "show")
  let btn = res.classes[1]
  assert_eq(btn.ancestors.length(), 2)
  assert_eq(btn.ancestors[0], ("Gtk", "Widget"))
  assert_eq(btn.ancestors[1], ("GObject", "Object"))
  match btn.constructors[0].ret_ty {
    TGObject("Gtk", "Button") => ()
    _ => abort("expected constructor return to specialize to Button")
  }
}

///|
test "resolve: transfer-full params allow GObject and copyable Boxed, reject others" {
  let glib_src =
    #|<?xml version="1.0"?>
    #|<repository version="1.2">
    #|  <namespace name="GLib" version="2.0" shared-library="libglib-2.0.so.0">
    #|    <record name="Bytes" opaque="1" glib:get-type="g_bytes_get_type">
    #|      <method name="ref" c:identifier="g_bytes_ref"><return-value transfer-ownership="full"><type name="Bytes" c:type="GBytes*"/></return-value></method>
    #|      <method name="unref" c:identifier="g_bytes_unref"><return-value transfer-ownership="none"><type name="none"/></return-value></method>
    #|    </record>
    #|    <record name="OpaqueNoCopy" opaque="1" glib:get-type="g_opaque_no_copy_get_type">
    #|    </record>
    #|  </namespace>
    #|</repository>
  let gobj_src =
    #|<?xml version="1.0"?>
    #|<repository version="1.2">
    #|  <namespace name="GObject" version="2.0" shared-library="libgobject-2.0.so.0">
    #|    <class name="Object" glib:type-name="GObject" glib:get-type="g_object_get_type"/>
    #|  </namespace>
    #|</repository>
  let gtk_src =
    #|<?xml version="1.0"?>
    #|<repository version="1.2">
    #|  <include name="GLib" version="2.0"/>
    #|  <include name="GObject" version="2.0"/>
    #|  <namespace name="Gtk" version="4.0" shared-library="libgtk-4.so.1">
    #|    <class name="Holder" parent="GObject.Object" glib:type-name="GtkHolder" glib:get-type="gtk_holder_get_type">
    #|      <method name="take_obj_and_bytes" c:identifier="gtk_holder_take_obj_and_bytes">
    #|        <return-value transfer-ownership="none"><type name="none"/></return-value>
    #|        <parameters>
    #|          <parameter name="obj" transfer-ownership="full"><type name="GObject.Object" c:type="GObject*"/></parameter>
    #|          <parameter name="data" transfer-ownership="full"><type name="GLib.Bytes" c:type="GBytes*"/></parameter>
    #|        </parameters>
    #|      </method>
    #|      <method name="take_str_full" c:identifier="gtk_holder_take_str_full">
    #|        <return-value transfer-ownership="none"><type name="none"/></return-value>
    #|        <parameters>
    #|          <parameter name="s" transfer-ownership="full"><type name="utf8" c:type="char*"/></parameter>
    #|        </parameters>
    #|      </method>
    #|      <method name="take_nocopy_boxed" c:identifier="gtk_holder_take_nocopy_boxed">
    #|        <return-value transfer-ownership="none"><type name="none"/></return-value>
    #|        <parameters>
    #|          <parameter name="o" transfer-ownership="full"><type name="GLib.OpaqueNoCopy" c:type="GOpaqueNoCopy*"/></parameter>
    #|        </parameters>
    #|      </method>
    #|    </class>
    #|  </namespace>
    #|</repository>
  let glib_ns = parse_gir(parse_xml(@utf8.encode(glib_src)).unwrap()).unwrap()
  let gobj_ns = parse_gir(parse_xml(@utf8.encode(gobj_src)).unwrap()).unwrap()
  let gtk_ns = parse_gir(parse_xml(@utf8.encode(gtk_src)).unwrap()).unwrap()
  let cfg_gtk = empty_config("Gtk")
  cfg_gtk.required_crates.push("GLib")
  cfg_gtk.required_crates.push("GObject")
  let world : GirWorld = {
    configs: Map([("Gtk", cfg_gtk)]),
    ns_to_pkg: Map([("GLib", "GLib"), ("GObject", "GObject"), ("Gtk", "Gtk")]),
    pkg_to_ns: Map([("GLib", "GLib"), ("GObject", "GObject"), ("Gtk", "Gtk")]),
    namespaces: Map([("GLib", glib_ns), ("GObject", gobj_ns), ("Gtk", gtk_ns)]),
    aliases: Map([]),
    classes: Map([
      ("GObject", Map([("Object", gobj_ns.classes[0])])),
      ("Gtk", Map([("Holder", gtk_ns.classes[0])])),
    ]),
    interfaces: Map([]),
    records: Map([
      ("GLib", Map([("Bytes", glib_ns.records[0]), ("OpaqueNoCopy", glib_ns.records[1])])),
    ]),
    enums: Map([]),
    callbacks: Map([]),
  }
  let res = resolve_package(world, cfg_gtk).unwrap()
  assert_eq(res.classes.length(), 1)
  let holder = res.classes[0]
  assert_eq(holder.methods.length(), 1)
  let m = holder.methods[0]
  assert_eq(m.mbt_name, "take_obj_and_bytes")
  assert_eq(m.params[0].transfer, "full")
  assert_eq(m.params[1].transfer, "full")
  assert_eq(holder.skips.length(), 2)
}
