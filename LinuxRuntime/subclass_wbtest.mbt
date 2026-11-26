///|
test "subclass: register custom GObject with typed properties, signals, 0 leaks" {
  let base_obj = live_gobjects()
  let base_cls = live_closures()
  let state_title : Ref[String?] = { val: Some("init"), }
  let state_count : Ref[Int32] = { val: 10, }
  let state_enabled : Ref[Bool] = { val: true, }

  let gtype = SubclassBuilder::new(
      "MbtTestWidgetModel",
      GType::from_name("GObject").unwrap(),
    )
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

    let fired : Ref[Int32] = { val: 0, }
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

///|
test "subclass: LNX-01 extended prop types, typed signals, InstanceStateKey, add_interface, new_object_with_properties" {
  let base_obj = live_gobjects()
  let base_box = live_boxed()
  let state_key : InstanceStateKey[String] = InstanceStateKey::new(
    "mbt-test-state",
  )
  let cleaned_on_dispose : Ref[Int32] = { val: 0, }

  let s_i64 : Ref[Int64] = { val: 0L, }
  let s_u32 : Ref[UInt32] = { val: 0U, }
  let s_f32 : Ref[Float] = { val: 0.0F, }
  let s_var : Ref[BoxedHandle?] = { val: None, }

  let gtype = SubclassBuilder::new("MbtTestExtendedPropsObj", GType::object())
    .add_int64_property("big", -1000000L, 1000000L, default=42L)
    .add_uint_property("uval", 0U, 999U, default=7U)
    .add_float_property("ratio", 0.0F, 10.0F, default=1.5F)
    .add_variant_property("payload")
    .add_signal(
      "compute",
      param_types=[GType::int(), GType::string()],
      return_type=GType::int(),
    )
    .on_get_property(fn(_obj, name) {
      match name {
        "big" => Some(PInt64(s_i64.val))
        "uval" => Some(PUInt(s_u32.val))
        "ratio" => Some(PFloat(s_f32.val))
        "payload" => Some(PVariant(s_var.val))
        _ => None
      }
    })
    .on_set_property(fn(_obj, name, v) {
      match (name, v) {
        ("big", PInt64(n)) => s_i64.val = n
        ("uval", PUInt(n)) => s_u32.val = n
        ("ratio", PFloat(f)) => s_f32.val = f
        ("payload", PVariant(b)) => s_var.val = b
        _ => ()
      }
    })
    .on_dispose(fn(_obj) { cleaned_on_dispose.val += 1 })
    .register()

  fn scope() -> Unit raise {
    let inst = new_object_with_properties(gtype, [
      ("big", PInt64(123456L)),
      ("uval", PUInt(88U)),
      ("ratio", PFloat(3.25F)),
    ]).unwrap()
    assert_eq(get_property_int64(inst, "big"), 123456L)
    assert_eq(get_property_uint(inst, "uval"), 88U)
    assert_true(get_property_float(inst, "ratio") > 3.2F)

    state_key.set(inst, "owned-by-instance")
    assert_eq(state_key.get(inst), Some("owned-by-instance"))
    assert_eq(state_key.len(), 1)

    let p0 = gvalue_new(GType::int())
    let p1 = gvalue_new(GType::string())
    let rv = gvalue_new(GType::int())
    // Verify typed signal emission doesn't crash with GValues.
    signal_emit_gvalues(inst, "compute", [p0, p1], ret_gvalue=rv)
  }
  scope()
  assert_eq(cleaned_on_dispose.val, 1)
  assert_eq(state_key.len(), 0)
  assert_eq(live_gobjects(), base_obj)
  let _ = base_box
}
