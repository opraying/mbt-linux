///|
#borrow(name)
extern "C" fn g_simple_action_new(name : Bytes, ty : UInt64) -> UInt64 = "g_simple_action_new"

///|
extern "C" fn g_simple_action_set_enabled_raw(action : UInt64, enabled : Bool) -> Unit = "g_simple_action_set_enabled"

///|
extern "C" fn g_action_activate_raw(action : UInt64, parameter : UInt64) -> Unit = "g_action_activate"

///|
extern "C" fn g_list_store_new(ty : UInt64) -> UInt64 = "g_list_store_new"

///|
extern "C" fn g_list_store_append_raw(store : UInt64, item : UInt64) -> Unit = "g_list_store_append"

///|
#borrow(name)
extern "C" fn g_quark_from_string(name : Bytes) -> UInt = "g_quark_from_string"

///|
#borrow(msg)
extern "C" fn g_error_new_literal(domain : UInt, code : Int, msg : Bytes) -> UInt64 = "g_error_new_literal"

///|
/// Raw glib calls take only an address, so the handle must outlive the call:
/// MoonBit drops a value right after its last use (before the extern runs).
fn g_simple_action_set_enabled(action : GObjectHandle, enabled : Bool) -> Unit {
  g_simple_action_set_enabled_raw(action.addr(), enabled)
  keep_alive_gobject(action)
}

///|
fn g_action_activate(action : GObjectHandle) -> Unit {
  g_action_activate_raw(action.addr(), 0UL)
  keep_alive_gobject(action)
}

///|
fn g_list_store_append(store : GObjectHandle, item : GObjectHandle) -> Unit {
  g_list_store_append_raw(store.addr(), item.addr())
  keep_alive_gobject(store)
  keep_alive_gobject(item)
}

///|
extern "C" fn g_initially_unowned_get_type() -> UInt64 = "g_initially_unowned_get_type"

///|
/// `GInitiallyUnowned` registers lazily, on its first `get_type()`.
fn unowned_type() -> GType {
  GType::from_raw(g_initially_unowned_get_type())
}

///|
fn g_object_type() -> GType {
  GType::from_name("GObject").unwrap()
}

///|
fn new_action(name : String) -> GObjectHandle {
  let raw = g_simple_action_new(utf8_cstr(name), 0UL)
  wrap_raw_full(raw).unwrap()
}

///|
test "strings: utf-8 / utf-16 round trips" {
  for s in ["", "hello", "你好，世界", "emoji 😀 ok", "tab\tnl\n", "é ñ ü"] {
    assert_eq(string_from_utf8(utf8_bytes(s)), s)
  }
  assert_eq(utf8_bytes("a").length(), 1)
  assert_eq(utf8_bytes("é").length(), 2)
  assert_eq(utf8_bytes("你").length(), 3)
  assert_eq(utf8_bytes("😀").length(), 4)
  // Malformed UTF-8 becomes U+FFFD, never garbage or a crash.
  assert_eq(string_from_utf8(b"a\xffb"), "a\u{FFFD}b")
  assert_eq(string_from_utf8(b"\xe4\xbd"), "\u{FFFD}\u{FFFD}")
  assert_eq(string_from_utf8(b"\xc0\x80"), "\u{FFFD}\u{FFFD}")
}

///|
test "strings: None sentinel is distinct from the empty string" {
  assert_true(string_or_none(string_or_null(None)) is None)
  assert_true(string_or_none(string_or_null(Some(""))) is Some(""))
  assert_true(string_or_none(string_or_null(Some("x"))) is Some("x"))
  assert_true(string_or_none("") is Some(""))
}

///|
test "gtype: names, is_a, Eq / Hash / Show / Debug" {
  let t = g_object_type()
  assert_eq(t.name(), "GObject")
  assert_true(t.is_a(t))
  assert_true(!t.is_invalid())
  assert_true(GType::from_name("NoSuchTypeXyz") is None)
  assert_true(GType::invalid().is_invalid())
  assert_eq(GType::invalid().name(), "")
  assert_eq(t, GType::from_raw(t.raw()))
  assert_eq(t.hash(), GType::from_raw(t.raw()).hash())
  assert_eq(t.to_string(), "GType(GObject)")
  let tu = unowned_type()
  assert_true(tu.is_a(t))
  assert_true(!t.is_a(tu))
}

///|
fn make_and_drop(base : Int) -> Unit raise {
  let t = g_object_type()
  let o = new_object(t).unwrap()
  assert_eq(o.ref_count(), 1)
  assert_true(!o.is_floating())
  assert_eq(o.type_name(), "GObject")
  assert_true(o.is_a(t))
  assert_eq(live_gobjects(), base + 1)
  assert_eq(o, o)
  assert_true(o.to_string().has_prefix("GObject@0x"))
  // A second wrapper over the same object takes its own reference.
  let o2 = wrap_raw_none(o.addr()).unwrap()
  assert_eq(o.ref_count(), 2)
  assert_eq(o, o2)
  assert_eq(o.hash(), o2.hash())
  assert_eq(live_gobjects(), base + 2)
  keep_alive_gobject(o)
  keep_alive_gobject(o2)
}

///|
test "gobject: handle lifecycle and leak counter" {
  let base = live_gobjects()
  make_and_drop(base)
  assert_eq(live_gobjects(), base)
}

///|
test "gobject: floating references are sunk exactly once" {
  let tu = unowned_type()
  let o = new_object(tu).unwrap()
  assert_true(!o.is_floating())
  assert_eq(o.ref_count(), 1)
}

///|
fn make_weak() -> WeakRef raise {
  let o = new_object(g_object_type()).unwrap()
  let w = WeakRef::new(o)
  assert_true(w.get() is Some(_))
  keep_alive_gobject(o)
  w
}

///|
test "gobject: WeakRef reads None once the object is gone" {
  let w = make_weak()
  assert_true(w.get() is None)
  let base = live_gobjects()
  let o = new_object(g_object_type()).unwrap()
  let w2 = WeakRef::new(o)
  match w2.get() {
    Some(s) => assert_eq(s, o)
    None => abort("weak ref must be live")
  }
  assert_eq(live_gobjects(), base + 1)
  keep_alive_gobject(o)
}

///|
struct TObj {
  obj : GObjectHandle
}

///|
impl IsGObject for TObj with as_gobject(self) {
  self.obj
}

///|
impl GObjectClass for TObj with from_gobject(h) {
  { obj: h }
}

///|
impl GObjectClass for TObj with static_gtype() {
  g_object_type()
}

///|
struct TUnowned {
  obj : GObjectHandle
}

///|
impl IsGObject for TUnowned with as_gobject(self) {
  self.obj
}

///|
impl GObjectClass for TUnowned with from_gobject(h) {
  { obj: h }
}

///|
impl GObjectClass for TUnowned with static_gtype() {
  unowned_type()
}

///|
test "gobject: checked downcast" {
  let o = new_object(g_object_type()).unwrap()
  let up : TObj? = cast(o)
  assert_true(up is Some(_))
  let down : TUnowned? = cast(o)
  assert_true(down is None)
  let u = new_object(unowned_type()).unwrap()
  let as_obj : TObj? = cast(u)
  assert_true(as_obj is Some(_))
  let as_unowned : TUnowned? = cast(u)
  assert_true(as_unowned is Some(_))
}

///|
test "gerror: stash, raise, clear" {
  let q = g_quark_from_string(b"test-domain-quark\x00")
  stash_gerror(g_error_new_literal(q, 42, b"boom!\x00"))
  let caught : GError? = try {
    check_gerror()
    None
  } catch {
    e => Some(e)
  }
  match caught {
    Some(e) => {
      assert_eq(e.code(), 42)
      assert_eq(e.message(), "boom!")
      assert_eq(e.domain_name(), "test-domain-quark")
      assert_eq(e.to_string(), "test-domain-quark (42): boom!")
    }
    None => abort("expected a pending GError")
  }
  // Raising clears it: a second check is a no-op.
  check_gerror()
  stash_gerror(g_error_new_literal(q, 1, b"ignored\x00"))
  clear_gerror()
  check_gerror()
}

///|
test "properties: string / bool round trip" {
  let a = new_action("props-action")
  assert_eq(get_property_string(a, "name"), Some("props-action"))
  assert_true(get_property_bool(a, "enabled"))
  set_property_bool(a, "enabled", false)
  assert_true(!get_property_bool(a, "enabled"))
}

///|
fn signal_stress(rounds : Int) -> Int raise {
  let action = new_action("stress")
  // The closure owns this object: it must be released with the closure.
  let captured = new_object(g_object_type()).unwrap()
  let count : Ref[Int] = { val: 0 }
  let id = connect_pointer(action, "activate", fn(_p) {
    count.val += 1
    ignore(captured.addr())
  })
  assert_true(id.is_valid())
  assert_true(is_connected(action, id))
  for i in 0..<rounds {
    g_action_activate(action)
    // Churn the allocator: a closure freed too early would be reused here.
    if i % 1000 == 0 {
      let junk : Array[Int] = Array::make(64, i)
      assert_eq(junk[0], i)
    }
  }
  block_handler(action, id)
  g_action_activate(action)
  unblock_handler(action, id)
  g_action_activate(action)
  disconnect(action, id)
  assert_true(!is_connected(action, id))
  g_action_activate(action)
  count.val
}

///|
test "signals: 100k emits, block / disconnect, no leaked closures or objects" {
  let objs = live_gobjects()
  let closures = live_closures()
  let n = signal_stress(100000)
  assert_eq(n, 100001)
  assert_eq(live_closures(), closures)
  assert_eq(live_gobjects(), objs)
}

///|
test "signals: unknown signal names fail cleanly" {
  let a = new_action("unknown")
  let closures = live_closures()
  let id = connect_void(a, "no-such-signal", fn() {  })
  assert_true(!id.is_valid())
  assert_eq(live_closures(), closures)
}

///|
test "signals: detailed notify and emit_void" {
  let a = new_action("notify")
  let seen : Ref[Int] = { val: 0 }
  let id = connect_pointer(a, "notify::enabled", fn(_pspec) { seen.val += 1 })
  assert_true(id.is_valid())
  g_simple_action_set_enabled(a, false)
  assert_eq(seen.val, 1)
  g_simple_action_set_enabled(a, false)
  assert_eq(seen.val, 1)
  g_simple_action_set_enabled(a, true)
  assert_eq(seen.val, 2)
  disconnect(a, id)
  g_simple_action_set_enabled(a, false)
  assert_eq(seen.val, 2)
}

///|
test "signals: three guint arguments (GListModel::items-changed)" {
  let store = wrap_raw_full(g_list_store_new(g_object_type().raw())).unwrap()
  let item = new_object(g_object_type()).unwrap()
  let log : Array[(UInt, UInt, UInt)] = []
  let id = connect_u32_u32_u32(store, "items-changed", fn(p, r, a) {
    log.push((p, r, a))
  })
  assert_true(id.is_valid())
  g_list_store_append(store, item)
  g_list_store_append(store, item)
  assert_eq(log.length(), 2)
  assert_eq(log[0], (0U, 0U, 1U))
  assert_eq(log[1], (1U, 0U, 1U))
  disconnect(store, id)
}

///|
test "sources: idle, timeout, once, remove" {
  let closures = live_closures()
  let idle : Ref[Int] = { val: 0 }
  let _ = idle_add(fn() {
    idle.val += 1
    idle.val < 3
  })
  main_run_for(50U)
  assert_eq(idle.val, 3)
  let ticks : Ref[Int] = { val: 0 }
  let _ = timeout_add(10U, fn() {
    ticks.val += 1
    ticks.val < 3
  })
  main_run_for(250U)
  assert_eq(ticks.val, 3)
  let once : Ref[Int] = { val: 0 }
  let _ = timeout_add_once(5U, fn() { once.val += 1 })
  main_run_for(60U)
  assert_eq(once.val, 1)
  let never : Ref[Int] = { val: 0 }
  let id = timeout_add(1000U, fn() {
    never.val += 1
    true
  })
  assert_true(source_remove(id))
  main_run_for(20U)
  assert_eq(never.val, 0)
  assert_eq(live_closures(), closures)
  let later : Ref[Int] = { val: 0 }
  let _ = idle_add(fn() {
    later.val += 1
    false
  })
  assert_true(main_iterate_pending() >= 1)
  assert_eq(later.val, 1)
}

///|
fn void_signal_source_type() -> GType {
  match GType::from_name("MbtRuntimeVoidSignalSource") {
    Some(t) => t
    None =>
      SubclassBuilder::new("MbtRuntimeVoidSignalSource", g_object_type())
      .add_void_signal("ping")
      .register()
  }
}

///|
fn bind_lifetime_target_drops_first_helper(
  source : GObjectHandle,
  fired : Ref[Int],
) -> SignalHandlerId raise {
  let target = new_object(g_object_type()).unwrap()
  let id = connect_pointer(source, "activate", fn(_p) { fired.val += 1 }).bind_lifetime(
    source, target,
  )
  assert_true(id.is_valid())
  assert_true(is_connected(source, id))
  g_action_activate(source)
  assert_eq(fired.val, 1)
  keep_alive_gobject(target)
  id
}

///|
fn bind_lifetime_target_drops_first_run(
  base_objs : Int,
  base_closures : Int,
) -> Unit raise {
  let source = new_action("bind-target-first")
  let fired : Ref[Int] = { val: 0 }
  let id = bind_lifetime_target_drops_first_helper(source, fired)
  // `target` was disposed on helper return -> handler auto-disconnected.
  assert_true(!is_connected(source, id))
  assert_eq(live_closures(), base_closures)
  assert_eq(live_gobjects(), base_objs + 1)
  g_action_activate(source)
  assert_eq(fired.val, 1)
  keep_alive_gobject(source)
}

///|
test "signals: bind_lifetime disconnects when target drops first" {
  let base_objs = live_gobjects()
  let base_closures = live_closures()
  bind_lifetime_target_drops_first_run(base_objs, base_closures)
  assert_eq(live_closures(), base_closures)
  assert_eq(live_gobjects(), base_objs)
}

///|
fn bind_lifetime_source_drops_first_helper(
  target : GObjectHandle,
  fired : Ref[Int],
) -> Unit raise {
  let source = new_action("bind-source-first")
  let id = connect_pointer(source, "activate", fn(_p) { fired.val += 1 }).bind_lifetime(
    source, target,
  )
  assert_true(id.is_valid())
  assert_true(is_connected(source, id))
  g_action_activate(source)
  assert_eq(fired.val, 1)
  keep_alive_gobject(source)
}

///|
fn bind_lifetime_source_drops_first_run(
  base_objs : Int,
  base_closures : Int,
) -> Unit raise {
  let target = new_object(g_object_type()).unwrap()
  let fired : Ref[Int] = { val: 0 }
  bind_lifetime_source_drops_first_helper(target, fired)
  assert_eq(fired.val, 1)
  // `source` was disposed first -> weak ref on `target` removed cleanly.
  assert_eq(live_closures(), base_closures)
  assert_eq(live_gobjects(), base_objs + 1)
  assert_eq(target.ref_count(), 1)
  keep_alive_gobject(target)
}

///|
test "signals: bind_lifetime cleans up weak watch when source drops first" {
  let base_objs = live_gobjects()
  let base_closures = live_closures()
  bind_lifetime_source_drops_first_run(base_objs, base_closures)
  assert_eq(live_closures(), base_closures)
  assert_eq(live_gobjects(), base_objs)
}

///|
fn bind_lifetime_same_object_helper(fired : Ref[Int]) -> Unit raise {
  let source = new_action("bind-same")
  let id = connect_pointer(source, "activate", fn(_p) { fired.val += 1 }).bind_lifetime(
    source, source,
  )
  assert_true(id.is_valid())
  assert_true(is_connected(source, id))
  g_action_activate(source)
  assert_eq(fired.val, 1)
  keep_alive_gobject(source)
}

///|
test "signals: bind_lifetime on same object is safe" {
  let base_objs = live_gobjects()
  let base_closures = live_closures()
  let fired : Ref[Int] = { val: 0 }
  bind_lifetime_same_object_helper(fired)
  assert_eq(fired.val, 1)
  assert_eq(live_closures(), base_closures)
  assert_eq(live_gobjects(), base_objs)
}

///|
fn connect_void_weak_helper(
  source : GObjectHandle,
  fired : Ref[Int],
  seen_addr : Ref[UInt64],
) -> (SignalHandlerId, UInt64) raise {
  let target : TObj = { obj: new_object(g_object_type()).unwrap() }
  let addr = IsGObject::addr(target)
  let id = connect_void_weak(source, "ping", target, fn(t) {
    seen_addr.val = IsGObject::addr(t)
    fired.val += 1
  })
  assert_true(id.is_valid())
  assert_true(is_connected(source, id))
  emit_void(source, "ping")
  assert_eq(fired.val, 1)
  assert_eq(seen_addr.val, addr)
  keep_alive_gobject(IsGObject::as_gobject(target))
  (id, addr)
}

///|
fn connect_void_weak_run(
  src_ty : GType,
  base_objs : Int,
  base_closures : Int,
) -> Unit raise {
  let source = new_object(src_ty).unwrap()
  let fired : Ref[Int] = { val: 0 }
  let seen_addr : Ref[UInt64] = { val: 0UL }
  let (id, _addr) = connect_void_weak_helper(source, fired, seen_addr)
  assert_true(!is_connected(source, id))
  assert_eq(live_closures(), base_closures)
  assert_eq(live_gobjects(), base_objs + 1)
  emit_void(source, "ping")
  assert_eq(fired.val, 1)
  keep_alive_gobject(source)
}

///|
test "signals: connect_void_weak breaks cycle and auto-disconnects with 0 leaks" {
  let src_ty = void_signal_source_type()
  let base_objs = live_gobjects()
  let base_closures = live_closures()
  connect_void_weak_run(src_ty, base_objs, base_closures)
  assert_eq(live_closures(), base_closures)
  assert_eq(live_gobjects(), base_objs)
}
