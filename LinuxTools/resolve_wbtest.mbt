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
      (
        "Gtk",
        Map([("Widget", gtk_ns.classes[0]), ("Button", gtk_ns.classes[1])]),
      ),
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
      (
        "GLib",
        Map([
          ("Bytes", glib_ns.records[0]),
          ("OpaqueNoCopy", glib_ns.records[1]),
        ]),
      ),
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

///|
test "resolve: async open_async naming, nullable finish out param, and 6-param callback" {
  let gobj_src =
    #|<?xml version="1.0"?>
    #|<repository version="1.2">
    #|  <namespace name="GObject" version="2.0" shared-library="libgobject-2.0.so.0">
    #|    <class name="Object" glib:type-name="GObject" glib:get-type="g_object_get_type"/>
    #|  </namespace>
    #|</repository>
  let gio_src =
    #|<?xml version="1.0"?>
    #|<repository version="1.2">
    #|  <include name="GObject" version="2.0"/>
    #|  <namespace name="Gio" version="2.0" shared-library="libgio-2.0.so.0">
    #|    <callback name="AsyncReadyCallback" c:type="GAsyncReadyCallback">
    #|      <return-value transfer-ownership="none"><type name="none"/></return-value>
    #|      <parameters>
    #|        <parameter name="source_object" transfer-ownership="none" nullable="1"><type name="GObject.Object" c:type="GObject*"/></parameter>
    #|        <parameter name="res" transfer-ownership="none"><type name="AsyncResult" c:type="GAsyncResult*"/></parameter>
    #|        <parameter name="user_data" transfer-ownership="none" nullable="1"><type name="gpointer" c:type="gpointer"/></parameter>
    #|      </parameters>
    #|    </callback>
    #|    <callback name="DBusSignalCallback" c:type="GDBusSignalCallback">
    #|      <return-value transfer-ownership="none"><type name="none"/></return-value>
    #|      <parameters>
    #|        <parameter name="connection" transfer-ownership="none"><type name="GObject.Object" c:type="GObject*"/></parameter>
    #|        <parameter name="sender_name" transfer-ownership="none" nullable="1"><type name="utf8" c:type="const gchar*"/></parameter>
    #|        <parameter name="object_path" transfer-ownership="none"><type name="utf8" c:type="const gchar*"/></parameter>
    #|        <parameter name="interface_name" transfer-ownership="none"><type name="utf8" c:type="const gchar*"/></parameter>
    #|        <parameter name="signal_name" transfer-ownership="none"><type name="utf8" c:type="const gchar*"/></parameter>
    #|        <parameter name="parameters" transfer-ownership="none"><type name="gint" c:type="gint"/></parameter>
    #|        <parameter name="user_data" transfer-ownership="none" nullable="1"><type name="gpointer" c:type="gpointer"/></parameter>
    #|      </parameters>
    #|    </callback>
    #|    <interface name="AsyncResult" glib:type-name="GAsyncResult" glib:get-type="g_async_result_get_type"/>
    #|    <class name="Cancellable" parent="GObject.Object" glib:type-name="GCancellable" glib:get-type="g_cancellable_get_type"/>
    #|    <class name="FileDialog" parent="GObject.Object" glib:type-name="GtkFileDialog" glib:get-type="gtk_file_dialog_get_type">
    #|      <method name="open" c:identifier="gtk_file_dialog_open">
    #|        <return-value transfer-ownership="none"><type name="none"/></return-value>
    #|        <parameters>
    #|          <parameter name="parent" transfer-ownership="none" nullable="1"><type name="GObject.Object" c:type="GObject*"/></parameter>
    #|          <parameter name="cancellable" transfer-ownership="none" nullable="1"><type name="Cancellable" c:type="GCancellable*"/></parameter>
    #|          <parameter name="callback" transfer-ownership="none" scope="async" closure="3"><type name="AsyncReadyCallback" c:type="GAsyncReadyCallback"/></parameter>
    #|          <parameter name="user_data" transfer-ownership="none" nullable="1"><type name="gpointer" c:type="gpointer"/></parameter>
    #|        </parameters>
    #|      </method>
    #|      <method name="open_finish" c:identifier="gtk_file_dialog_open_finish" throws="1">
    #|        <return-value transfer-ownership="full"><type name="GObject.Object" c:type="GObject*"/></return-value>
    #|        <parameters>
    #|          <parameter name="result" transfer-ownership="none"><type name="AsyncResult" c:type="GAsyncResult*"/></parameter>
    #|        </parameters>
    #|      </method>
    #|    </class>
    #|    <class name="SocketListener" parent="GObject.Object" glib:type-name="GSocketListener" glib:get-type="g_socket_listener_get_type">
    #|      <method name="accept_async" c:identifier="g_socket_listener_accept_async">
    #|        <return-value transfer-ownership="none"><type name="none"/></return-value>
    #|        <parameters>
    #|          <parameter name="cancellable" transfer-ownership="none" nullable="1"><type name="Cancellable" c:type="GCancellable*"/></parameter>
    #|          <parameter name="callback" transfer-ownership="none" scope="async" closure="2"><type name="AsyncReadyCallback" c:type="GAsyncReadyCallback"/></parameter>
    #|          <parameter name="user_data" transfer-ownership="none" nullable="1"><type name="gpointer" c:type="gpointer"/></parameter>
    #|        </parameters>
    #|      </method>
    #|      <method name="accept_finish" c:identifier="g_socket_listener_accept_finish" throws="1">
    #|        <return-value transfer-ownership="full"><type name="GObject.Object" c:type="GObject*"/></return-value>
    #|        <parameters>
    #|          <parameter name="result" transfer-ownership="none"><type name="AsyncResult" c:type="GAsyncResult*"/></parameter>
    #|          <parameter name="source_object" direction="out" caller-allocates="0" transfer-ownership="none" nullable="1"><type name="GObject.Object" c:type="GObject**"/></parameter>
    #|        </parameters>
    #|      </method>
    #|      <method name="bad_finish_async" c:identifier="g_socket_listener_bad_finish_async">
    #|        <return-value transfer-ownership="none"><type name="none"/></return-value>
    #|        <parameters>
    #|          <parameter name="callback" transfer-ownership="none" scope="async" closure="1"><type name="AsyncReadyCallback" c:type="GAsyncReadyCallback"/></parameter>
    #|          <parameter name="user_data" transfer-ownership="none" nullable="1"><type name="gpointer" c:type="gpointer"/></parameter>
    #|        </parameters>
    #|      </method>
    #|      <method name="bad_finish_finish" c:identifier="g_socket_listener_bad_finish_finish">
    #|        <return-value transfer-ownership="none"><type name="none"/></return-value>
    #|        <parameters>
    #|          <parameter name="result" transfer-ownership="none"><type name="AsyncResult" c:type="GAsyncResult*"/></parameter>
    #|          <parameter name="required_out" direction="out" caller-allocates="0" transfer-ownership="none"><type name="gint" c:type="gint*"/></parameter>
    #|        </parameters>
    #|      </method>
    #|    </class>
    #|    <class name="DBusConnection" parent="GObject.Object" glib:type-name="GDBusConnection" glib:get-type="g_dbus_connection_get_type">
    #|      <method name="signal_subscribe" c:identifier="g_dbus_connection_signal_subscribe">
    #|        <return-value transfer-ownership="none"><type name="guint"/></return-value>
    #|        <parameters>
    #|          <parameter name="sender" transfer-ownership="none" nullable="1"><type name="utf8" c:type="const gchar*"/></parameter>
    #|          <parameter name="callback" transfer-ownership="none" scope="notified" closure="2" destroy="3"><type name="DBusSignalCallback" c:type="GDBusSignalCallback"/></parameter>
    #|          <parameter name="user_data" transfer-ownership="none" nullable="1"><type name="gpointer" c:type="gpointer"/></parameter>
    #|          <parameter name="user_data_free_func" transfer-ownership="none" nullable="1"><type name="GLib.DestroyNotify" c:type="GDestroyNotify"/></parameter>
    #|        </parameters>
    #|      </method>
    #|    </class>
    #|  </namespace>
    #|</repository>
  let gobj_ns = parse_gir(parse_xml(@utf8.encode(gobj_src)).unwrap()).unwrap()
  let gio_ns = parse_gir(parse_xml(@utf8.encode(gio_src)).unwrap()).unwrap()
  let cfg_gio = empty_config("Gio")
  cfg_gio.required_crates.push("GObject")
  let world : GirWorld = {
    configs: Map([("Gio", cfg_gio)]),
    ns_to_pkg: Map([("GObject", "GObject"), ("Gio", "Gio")]),
    pkg_to_ns: Map([("GObject", "GObject"), ("Gio", "Gio")]),
    namespaces: Map([("GObject", gobj_ns), ("Gio", gio_ns)]),
    aliases: Map([]),
    classes: Map([
      ("GObject", Map([("Object", gobj_ns.classes[0])])),
      (
        "Gio",
        Map([
          ("Cancellable", gio_ns.classes[0]),
          ("FileDialog", gio_ns.classes[1]),
          ("SocketListener", gio_ns.classes[2]),
          ("DBusConnection", gio_ns.classes[3]),
        ]),
      ),
    ]),
    interfaces: Map([("Gio", Map([("AsyncResult", gio_ns.interfaces[0])]))]),
    records: Map([]),
    enums: Map([]),
    callbacks: Map([
      (
        "Gio",
        Map([
          ("AsyncReadyCallback", gio_ns.callbacks[0]),
          ("DBusSignalCallback", gio_ns.callbacks[1]),
        ]),
      ),
    ]),
  }
  let res = resolve_package(world, cfg_gio).unwrap()
  let fd = res.classes[2]
  assert_eq(fd.name, "FileDialog")
  assert_eq(fd.async_methods.length(), 1)
  assert_eq(fd.async_methods[0].mbt_name, "open_async")
  assert_eq(fd.async_methods[0].finish_extra_nulls, 0)

  let sl = res.classes[3]
  assert_eq(sl.name, "SocketListener")
  assert_eq(sl.async_methods.length(), 1)
  assert_eq(sl.async_methods[0].mbt_name, "accept_async")
  assert_eq(sl.async_methods[0].finish_extra_nulls, 1)

  let dbus = res.classes[4]
  assert_eq(dbus.name, "DBusConnection")
  assert_eq(dbus.methods.length(), 1)
  assert_eq(dbus.methods[0].mbt_name, "signal_subscribe")
  match dbus.methods[0].cb_param {
    Some(cb) => assert_eq(cb.params.length(), 6)
    None => abort("expected 6-param callback to resolve")
  }
}

///|
test "parse_int64_str uses strconv" {
  assert_eq(parse_int64_str("  -12 "), Some(-12L))
  assert_eq(parse_int64_str("0xff"), Some(255L))
  assert_eq(parse_int64_str("0X10"), Some(16L))
  assert_eq(parse_int64_str(""), None)
  assert_eq(parse_int64_str("12x"), None)
  assert_eq(parse_int64_str("999999999999999999999"), None)
}

///|
test "to_snake_case collapses acronym runs (L8)" {
  assert_eq(to_snake_case("IOStream"), "io_stream")
  assert_eq(to_snake_case("GLContext"), "gl_context")
  assert_eq(to_snake_case("DBusProxy"), "d_bus_proxy")
  assert_eq(to_snake_case("UTF8"), "utf8")
  assert_eq(to_snake_case("Button"), "button")
  assert_eq(to_snake_case("focus-in-event"), "focus_in_event")
}
