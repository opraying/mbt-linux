///|
test "gir: parse namespace, classes, signals, records, enums" {
  let src =
    #|<?xml version="1.0"?>
    #|<repository version="1.2">
    #|  <include name="Gdk" version="4.0"/>
    #|  <namespace name="Gtk" version="4.0" shared-library="libgtk-4.so.1">
    #|    <alias name="Allocation" c:type="GtkAllocation"><type name="Gdk.Rectangle"/></alias>
    #|    <enumeration name="Orientation" glib:get-type="gtk_orientation_get_type">
    #|      <member name="horizontal" value="0" c:identifier="GTK_ORIENTATION_HORIZONTAL"/>
    #|      <member name="vertical" value="1" c:identifier="GTK_ORIENTATION_VERTICAL"/>
    #|    </enumeration>
    #|    <class name="Button" parent="Widget" glib:type-name="GtkButton" glib:get-type="gtk_button_get_type">
    #|      <doc>A push button.</doc>
    #|      <implements name="Actionable"/>
    #|      <constructor name="new_with_label" c:identifier="gtk_button_new_with_label">
    #|        <return-value transfer-ownership="none"><type name="Widget"/></return-value>
    #|        <parameters><parameter name="label" transfer-ownership="none"><type name="utf8"/></parameter></parameters>
    #|      </constructor>
    #|      <glib:signal name="clicked" when="first">
    #|        <return-value transfer-ownership="none"><type name="none"/></return-value>
    #|      </glib:signal>
    #|    </class>
    #|  </namespace>
    #|</repository>
  let root = match parse_xml(@utf8.encode(src)) {
    Ok(r) => r
    Err(e) => abort(e)
  }
  let ns = match parse_gir(root) {
    Ok(n) => n
    Err(e) => abort(e)
  }
  assert_eq(ns.name, "Gtk")
  assert_eq(ns.includes.length(), 1)
  assert_eq(ns.includes[0].name, "Gdk")
  assert_eq(ns.aliases.length(), 1)
  assert_eq(ns.enums.length(), 1)
  assert_eq(ns.enums[0].members.length(), 2)
  assert_eq(ns.classes.length(), 1)
  let b = ns.classes[0]
  assert_eq(b.name, "Button")
  assert_eq(b.parent, "Widget")
  assert_eq(b.implements, ["Actionable"])
  assert_eq(b.constructors.length(), 1)
  assert_eq(b.constructors[0].params.length(), 1)
  assert_eq(b.signals.length(), 1)
  assert_eq(b.signals[0].name, "clicked")
}
