///|
test "subclass: register custom GObject with typed properties, signals, 0 leaks" {
  let base_obj = live_gobjects()
  let base_cls = live_closures()
  let state_title : Ref[String?] = { val: Some("init") }
  let state_count : Ref[Int] = { val: 10 }
  let state_enabled : Ref[Bool] = { val: true }

  let gtype = SubclassBuilder::new("MbtTestWidgetModel", GType::from_name("GObject").unwrap())
    .add_string_property("title", default="init")
    .add_int_property("count", 0, 1000, default=10)
    .add_bool_property("enabled", default=true)
    .add_void_signal("updated")
    .on_get_property(fn(_obj, name) {
      if name == "title" {
        Some(PString(state_title.val))
      } else if name == "count" {
        Some(PInt(state_count.val))
      } else if name == "enabled" {
        Some(PBool(state_enabled.val))
      } else {
        None
      }
    })
    .on_set_property(fn(_obj, name, v) {
      match (name, v) {
        ("title", PString(s)) => state_title.val = s
        ("count", PInt(n)) => state_count.val = n
        ("enabled", PBool(b)) => state_enabled.val = b
        _ => ()
      }
    })
    .register()
  assert_true(!gtype.is_invalid())
  assert_eq(gtype.name(), "MbtTestWidgetModel")

  fn scope() -> Unit raise {
    let inst = new_object(gtype).unwrap()
    assert_eq(inst.type_name(), "MbtTestWidgetModel")
    assert_eq(get_property_string(inst, "title"), Some("init"))
    set_property_string(inst, "title", Some("hello MoonBit"))
    assert_eq(get_property_string(inst, "title"), Some("hello MoonBit"))

    set_property_bool(inst, "enabled", false)
    assert_true(!get_property_bool(inst, "enabled"))

    let fired : Ref[Int] = { val: 0 }
    let sid = connect_void(inst, "updated", fn() { fired.val += 1 })
    assert_true(sid.is_valid())
    emit_void(inst, "updated")
    assert_eq(fired.val, 1)
    disconnect(inst, sid)
    let _ = base_cls
  }
  scope()
  assert_eq(live_gobjects(), base_obj)
  let _ = state_count
}
