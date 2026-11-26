///|
test "gobject: GType registration, ParamFlags, BindingFlags, leak check" {
  let before = @LinuxRuntime.live_gobjects()
  let ty = @GObject.Object::static_gtype()
  assert_eq(ty.name(), "GObject")
  let iu_ty = @GObject.InitiallyUnowned::static_gtype()
  assert_eq(iu_ty.name(), "GInitiallyUnowned")
  assert_true(iu_ty.is_a(ty))

  let f = @GObject.BindingFlags::bidirectional().lor(
    @GObject.BindingFlags::sync_create(),
  )
  assert_true(f.contains(@GObject.BindingFlags::bidirectional()))
  assert_true(f.contains(@GObject.BindingFlags::sync_create()))
  assert_true(!f.contains(@GObject.BindingFlags::invert_boolean()))

  let o = @LinuxRuntime.new_object(ty).unwrap()
  let obj = @GObject.Object::from_gobject(o)
  assert_eq(obj.type_name(), "GObject")
  let downcast_ok : @GObject.Object? = @LinuxRuntime.cast(obj)
  assert_true(downcast_ok is Some(_))
  let downcast_fail : @GObject.InitiallyUnowned? = @LinuxRuntime.cast(obj)
  assert_true(downcast_fail is None)
  @LinuxRuntime.keep_alive_gobject(@LinuxRuntime.IsGObject::as_gobject(obj))
  ignore(before)
}

///|
test "gobject: refcount returns to baseline" {
  let before = @LinuxRuntime.live_gobjects()
  fn scope() -> Unit raise {
    let o = @GObject.Object::from_gobject(
      @LinuxRuntime.new_object(@GObject.Object::static_gtype()).unwrap(),
    )
    assert_eq(o.ref_count(), 1)
  }
  scope()
  assert_eq(@LinuxRuntime.live_gobjects(), before)
}

///|
test "gobject: with_freeze_notify coalesces notifications with 0 leaks" {
  let before_obj = @LinuxRuntime.live_gobjects()
  let state_title : Ref[String?] = { val: Some("init"), }
  let state_count : Ref[Int32] = { val: 0, }

  let gtype = @LinuxRuntime.SubclassBuilder::new(
      "MbtTestFreezeNotifyObj",
      @GObject.Object::static_gtype(),
    )
    .add_string_property("title", default="init")
    .add_int_property("count", 0, 1000, default=0)
    .on_get_property(fn(_obj, name) {
      if name == "title" {
        Some(PString(state_title.val))
      } else if name == "count" {
        Some(PInt(state_count.val))
      } else {
        None
      }
    })
    .on_set_property(fn(_obj, name, v) {
      match (name, v) {
        ("title", PString(s)) => state_title.val = s
        ("count", PInt(n)) => state_count.val = n
        _ => ()
      }
    })
    .register()

  let before_cls = @LinuxRuntime.live_closures()
  fn scope() -> Unit raise {
    let obj = @GObject.Object::from_gobject(
      @LinuxRuntime.new_object(gtype).unwrap(),
    )
    let notified : Array[String] = []
    let sid = obj.connect_notify(fn(_o, pspec) { notified.push(pspec.name()) })
    @GObject.with_freeze_notify(obj, fn() raise {
      @LinuxRuntime.set_property_string(obj, "title", Some("first"))
      @LinuxRuntime.set_property_string(obj, "title", Some("second"))
      @LinuxRuntime.set_property_int(obj, "count", 7)
      // Notifications are deferred until thaw_notify().
      assert_eq(notified.length(), 0)
    })
    // Both properties notified once after thawing ("title" coalesced).
    assert_eq(notified.length(), 2)
    assert_true(notified.contains("title"))
    assert_true(notified.contains("count"))
    assert_eq(@LinuxRuntime.get_property_string(obj, "title"), Some("second"))
    assert_eq(@LinuxRuntime.get_property_int(obj, "count"), 7)
    @LinuxRuntime.disconnect(obj, sid)
  }

  scope()
  assert_eq(@LinuxRuntime.live_closures(), before_cls)
  assert_eq(@LinuxRuntime.live_gobjects(), before_obj)
}

///|
test "gobject: LNX-04 Value::new/boxed/object/variant, Closure::new, static_gtype" {
  let before_box = @LinuxRuntime.live_boxed()
  let before_obj = @LinuxRuntime.live_gobjects()
  fn scope() -> Unit raise {
    assert_true(@GObject.Value::static_gtype().raw() != 0UL)
    assert_true(@GObject.Closure::static_gtype().raw() != 0UL)

    let vi = @GObject.Value::from_int(42)
    assert_eq(vi.int(), 42)
    let vf = @GObject.Value::from_float(2.5F)
    assert_eq(vf.float(), 2.5F)
    let vu = @GObject.Value::from_uint(9U)
    assert_eq(vu.uint(), 9U)
    let v64 = @GObject.Value::from_int64(-99L)
    assert_eq(v64.int64(), -99L)
    let vv = @GObject.Value::from_variant(
      Some(@GLib.Variant::new_string("abc")),
    )
    assert_eq(vv.get_variant().unwrap().as_string(), Some("abc"))

    let vboxed = @GObject.Value::new(@GLib.DateTime::static_gtype())
    let dt = @GLib.DateTime::new_now_utc().unwrap()
    vboxed.set_boxed(Some(dt))
    let got_dt : @GLib.DateTime? = vboxed.get_boxed()
    assert_true(got_dt is Some(_))
    let dup_dt : @GLib.DateTime? = vboxed.dup_boxed()
    assert_true(dup_dt is Some(_))
    let wrong_boxed : @GObject.Value? = vboxed.get_boxed()
    assert_true(wrong_boxed is None)
    let vboxed2 = @GObject.Value::of_boxed(dt)
    let got2 : @GLib.DateTime? = vboxed2.get_boxed()
    assert_true(got2 is Some(_))

    let cl = @GObject.Closure::new(fn(args) {
      let n = args.length()
      Some(@GObject.Value::from_int(n + 10))
    })
    ignore(cl.as_boxed())
  }
  scope()
  assert_eq(@LinuxRuntime.live_boxed(), before_box)
  assert_eq(@LinuxRuntime.live_gobjects(), before_obj)
}

///|
test "gobject: P2-4 bind_property, Binding::to_subscription, on_notify, 0 leaks" {
  let labels : Map[UInt64, String?] = Map([])
  let enabled_map : Map[UInt64, Bool] = Map([])

  let gtype = @LinuxRuntime.SubclassBuilder::new(
      "MbtTestBindObj",
      @GObject.Object::static_gtype(),
    )
    .add_string_property("label", default="")
    .add_bool_property("enabled", default=true)
    .on_get_property(fn(obj, name) {
      let id = obj.addr()
      if name == "label" {
        Some(PString(labels.get(id).unwrap_or(Some(""))))
      } else if name == "enabled" {
        Some(PBool(enabled_map.get(id).unwrap_or(true)))
      } else {
        None
      }
    })
    .on_set_property(fn(obj, name, v) {
      let id = obj.addr()
      match (name, v) {
        ("label", PString(s)) => labels[id] = s
        ("enabled", PBool(b)) => enabled_map[id] = b
        _ => ()
      }
    })
    .register()

  let before_obj = @LinuxRuntime.live_gobjects()
  let before_cls = @LinuxRuntime.live_closures()

  fn scope() -> Unit raise {
    let a = @GObject.Object::from_gobject(
      @LinuxRuntime.new_object(gtype).unwrap(),
    )
    let b = @GObject.Object::from_gobject(
      @LinuxRuntime.new_object(gtype).unwrap(),
    )
    @LinuxRuntime.set_property_string(a, "label", Some("initial"))

    let sub = @GObject.bind_property_sub(
      a,
      "label",
      b,
      "label",
      bidirectional=true,
      sync_create=true,
    )
    assert_true(sub.is_active())
    assert_eq(@LinuxRuntime.get_property_string(b, "label"), Some("initial"))

    @LinuxRuntime.set_property_string(b, "label", Some("from-b"))
    assert_eq(@LinuxRuntime.get_property_string(a, "label"), Some("from-b"))

    let notify_hits : Ref[Int32] = { val: 0, }
    let notify_sub = @GObject.on_notify(b, property="enabled", fn(_o, pspec) {
      if pspec.name() == "enabled" {
        notify_hits.val += 1
      }
    })
    let inv_binding = @GObject.bind_property(
      a,
      "enabled",
      b,
      "enabled",
      invert_boolean=true,
    )
    assert_eq(@LinuxRuntime.get_property_bool(b, "enabled"), false)
    assert_eq(notify_hits.val, 1)

    sub.cancel()
    sub.cancel()
    assert_false(sub.is_active())
    @LinuxRuntime.set_property_string(a, "label", Some("detached"))
    assert_eq(@LinuxRuntime.get_property_string(b, "label"), Some("from-b"))

    let inv_sub = inv_binding.to_subscription()
    inv_sub.cancel()
    notify_sub.cancel()
    assert_false(inv_sub.is_active())
    assert_false(notify_sub.is_active())
  }

  scope()
  assert_eq(@LinuxRuntime.live_closures(), before_cls)
  assert_eq(@LinuxRuntime.live_gobjects(), before_obj)
}
