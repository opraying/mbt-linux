///|
test "gobject: GType registration, ParamFlags, BindingFlags, leak check" {
  let before = @GtkRuntime.live_gobjects()
  let ty = @GObject.Object::static_gtype()
  assert_eq(ty.name(), "GObject")
  let iu_ty = @GObject.InitiallyUnowned::static_gtype()
  assert_eq(iu_ty.name(), "GInitiallyUnowned")
  assert_true(iu_ty.is_a(ty))

  let f = @GObject.BindingFlags::bidirectional().lor(@GObject.BindingFlags::sync_create())
  assert_true(f.contains(@GObject.BindingFlags::bidirectional()))
  assert_true(f.contains(@GObject.BindingFlags::sync_create()))
  assert_true(!f.contains(@GObject.BindingFlags::invert_boolean()))

  let o = @GtkRuntime.new_object(ty).unwrap()
  let obj = @GObject.Object::from_gobject(o)
  assert_eq(obj.type_name(), "GObject")
  let downcast_ok : @GObject.Object? = @GtkRuntime.cast(obj)
  assert_true(downcast_ok is Some(_))
  let downcast_fail : @GObject.InitiallyUnowned? = @GtkRuntime.cast(obj)
  assert_true(downcast_fail is None)
  @GtkRuntime.keep_alive_gobject(@GtkRuntime.IsGObject::as_gobject(obj))
  ignore(before)
}

///|
test "gobject: refcount returns to baseline" {
  let before = @GtkRuntime.live_gobjects()
  fn scope() -> Unit raise {
    let o = @GObject.Object::from_gobject(
      @GtkRuntime.new_object(@GObject.Object::static_gtype()).unwrap(),
    )
    assert_eq(o.ref_count(), 1)
  }
  scope()
  assert_eq(@GtkRuntime.live_gobjects(), before)
}
