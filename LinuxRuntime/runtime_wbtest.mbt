///|
#borrow(name)
extern "C" fn g_simple_action_new(name : Bytes, ty : UInt64) -> UInt64 = "g_simple_action_new"

///|
extern "C" fn g_simple_action_set_enabled_raw(
  action : UInt64,
  enabled : Bool,
) -> Unit = "g_simple_action_set_enabled"

///|
extern "C" fn g_action_activate_raw(
  action : UInt64,
  parameter : UInt64,
) -> Unit = "g_action_activate"

///|
extern "C" fn g_list_store_new(ty : UInt64) -> UInt64 = "g_list_store_new"

///|
extern "C" fn g_list_store_append_raw(store : UInt64, item : UInt64) -> Unit = "g_list_store_append"

///|
#borrow(name)
extern "C" fn g_quark_from_string(name : Bytes) -> UInt32 = "g_quark_from_string"

///|
#borrow(msg)
extern "C" fn g_error_new_literal(
  domain : UInt32,
  code : Int32,
  msg : Bytes,
) -> UInt64 = "g_error_new_literal"

///|
extern "C" fn g_list_model_get_item_type_raw(model : UInt64) -> UInt64 = "g_list_model_get_item_type"

///|
extern "C" fn g_list_model_get_n_items_raw(model : UInt64) -> UInt32 = "g_list_model_get_n_items"

///|
extern "C" fn g_list_model_get_item_raw(model : UInt64, pos : UInt32) -> UInt64 = "g_list_model_get_item"

///|
#borrow(path)
extern "C" fn g_dbus_object_manager_server_new_raw(path : Bytes) -> UInt64 = "g_dbus_object_manager_server_new"

///|
#borrow(path)
extern "C" fn g_dbus_object_skeleton_new_raw(path : Bytes) -> UInt64 = "g_dbus_object_skeleton_new"

///|
#borrow(name)
extern "C" fn g_signal_lookup_raw(name : Bytes, itype : UInt64) -> UInt32 = "g_signal_lookup"

///|
#borrow(val)
extern "C" fn g_value_init_raw(
  val : FixedArray[UInt64],
  gtype : UInt64,
) -> UInt64 = "g_value_init"

///|
#borrow(val)
extern "C" fn g_value_set_object_raw(
  val : FixedArray[UInt64],
  obj : UInt64,
) -> Unit = "g_value_set_object"

///|
#borrow(val)
extern "C" fn g_value_unset_raw(val : FixedArray[UInt64]) -> Unit = "g_value_unset"

///|
#borrow(vals)
extern "C" fn g_signal_emitv_raw(
  vals : FixedArray[UInt64],
  signal_id : UInt32,
  detail : UInt32,
  ret_val : UInt64,
) -> Unit = "g_signal_emitv"

///|
#borrow(obj, name, closure)
extern "C" fn linux_sig_connect_void_test_ffi(
  obj : GObjectHandle,
  name : String,
  invoke : FuncRef[((GObjectHandle) -> Unit, NullableHandle) -> Unit],
  closure : (GObjectHandle) -> Unit,
  after : Bool,
) -> UInt64 = "linux_sig_connect_void"

///|
#borrow(obj, name, closure)
extern "C" fn linux_sig_connect_void_u32_u32_u32_test_ffi(
  obj : GObjectHandle,
  name : String,
  invoke : FuncRef[
    (
      (GObjectHandle, UInt32, UInt32, UInt32) -> Unit,
      NullableHandle,
      UInt32,
      UInt32,
      UInt32,
    ) -> Unit,
  ],
  closure : (GObjectHandle, UInt32, UInt32, UInt32) -> Unit,
  after : Bool,
) -> UInt64 = "linux_sig_connect_void_u32_u32_u32"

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
  for
    s in [
      "", "hello", "你好，世界", "emoji 😀 ok", "tab\tnl\n", "é ñ ü",
    ] {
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
test "strings: embedded NUL bytes preserved in string_from_utf8" {
  let s = string_from_utf8(b"ab\x00cd")
  assert_eq(s.length(), 5)
  assert_eq(s.code_unit_at(0), 97)
  assert_eq(s.code_unit_at(1), 98)
  assert_eq(s.code_unit_at(2), 0)
  assert_eq(s.code_unit_at(3), 99)
  assert_eq(s.code_unit_at(4), 100)
  assert_eq(utf8_bytes(s), b"ab\x00cd")

  // Embedded NUL combined with multi-byte UTF-8
  let s2 = string_from_utf8(b"a\x00\xc3\xa9")
  assert_eq(s2.length(), 3)
  assert_eq(s2.code_unit_at(0), 97)
  assert_eq(s2.code_unit_at(1), 0)
  assert_eq(s2.code_unit_at(2), 0xE9)
  assert_eq(utf8_bytes(s2), b"a\x00\xc3\xa9")
}

///|
test "strings: 180-char ASCII stack fast path and non-ASCII fallback" {
  let buf = StringBuilder()
  for i in 0..<180 {
    buf.write_char(Int32::unsafe_to_char(97 + i % 26))
  }
  let ascii180 = buf.to_string()
  assert_eq(ascii180.length(), 180)
  let b180 = utf8_bytes(ascii180)
  assert_eq(b180.length(), 180)
  assert_eq(string_from_utf8(b180), ascii180)
  let cstr180 = utf8_cstr(ascii180)
  assert_eq(cstr180.length(), 181)
  assert_eq(cstr180[180], b'\x00')

  // Boundary 255-char pure ASCII (max stack_buf[256] fit) and 256-char (heap)
  let buf255 = StringBuilder()
  for i in 0..<255 {
    buf255.write_char(Int32::unsafe_to_char(65 + i % 26))
  }
  let ascii255 = buf255.to_string()
  assert_eq(string_from_utf8(utf8_bytes(ascii255)), ascii255)
  let ascii256 = ascii255 + "Z"
  assert_eq(string_from_utf8(utf8_bytes(ascii256)), ascii256)

  // Speculative ASCII stack -> heap spill when non-ASCII appears past index 85
  let mixed = ascii180 + "é😀"
  assert_eq(string_from_utf8(utf8_bytes(mixed)), mixed)
}

///|
test "runtime: is_realtime_thread is false on normal host thread" {
  assert_true(!is_realtime_thread())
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
fn make_and_drop(base : Int32) -> Unit raise {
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
fn make_weak() -> WeakRef[GObjectHandle] raise {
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
struct TObj(GObjectHandle)

///|
impl IsGObject for TObj with fn as_gobject(self) {
  self.0
}

///|
impl GObjectClass for TObj with fn from_gobject(h) {
  TObj(h)
}

///|
impl GObjectClass for TObj with fn static_gtype() {
  g_object_type()
}

///|
struct TUnowned(GObjectHandle)

///|
impl IsGObject for TUnowned with fn as_gobject(self) {
  self.0
}

///|
impl GObjectClass for TUnowned with fn from_gobject(h) {
  TUnowned(h)
}

///|
impl GObjectClass for TUnowned with fn static_gtype() {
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
      assert_eq(e.domain(), "test-domain-quark")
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
fn signal_stress(rounds : Int32) -> Int32 raise {
  let action = new_action("stress")
  // The closure owns this object: it must be released with the closure.
  let captured = new_object(g_object_type()).unwrap()
  let count : Ref[Int32] = { val: 0, }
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
      let junk : Array[Int32] = Array::make(64, i)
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
  let seen : Ref[Int32] = { val: 0, }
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
  let log : Array[(UInt32, UInt32, UInt32)] = []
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
  let idle : Ref[Int32] = { val: 0, }
  let _ = idle_add(fn() {
    idle.val += 1
    idle.val < 3
  })
  main_run_for(50U)
  assert_eq(idle.val, 3)
  let ticks : Ref[Int32] = { val: 0, }
  let _ = timeout_add(10U, fn() {
    ticks.val += 1
    ticks.val < 3
  })
  main_run_for(250U)
  assert_eq(ticks.val, 3)
  let once : Ref[Int32] = { val: 0, }
  let _ = timeout_add_once(5U, fn() { once.val += 1 })
  main_run_for(60U)
  assert_eq(once.val, 1)
  let never : Ref[Int32] = { val: 0, }
  let id = timeout_add(1000U, fn() {
    never.val += 1
    true
  })
  assert_true(source_remove(id))
  main_run_for(20U)
  assert_eq(never.val, 0)
  assert_eq(live_closures(), closures)
  let later : Ref[Int32] = { val: 0, }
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
  fired : Ref[Int32],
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
  base_objs : Int32,
  base_closures : Int32,
) -> Unit raise {
  let source = new_action("bind-target-first")
  let fired : Ref[Int32] = { val: 0, }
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
  fired : Ref[Int32],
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
  base_objs : Int32,
  base_closures : Int32,
) -> Unit raise {
  let target = new_object(g_object_type()).unwrap()
  let fired : Ref[Int32] = { val: 0, }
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
fn bind_lifetime_same_object_helper(fired : Ref[Int32]) -> Unit raise {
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
  let fired : Ref[Int32] = { val: 0, }
  bind_lifetime_same_object_helper(fired)
  assert_eq(fired.val, 1)
  assert_eq(live_closures(), base_closures)
  assert_eq(live_gobjects(), base_objs)
}

///|
fn connect_void_weak_helper(
  source : GObjectHandle,
  fired : Ref[Int32],
  seen_addr : Ref[UInt64],
) -> (SignalHandlerId, UInt64) raise {
  let target = TObj(new_object(g_object_type()).unwrap())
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
  base_objs : Int32,
  base_closures : Int32,
) -> Unit raise {
  let source = new_object(src_ty).unwrap()
  let fired : Ref[Int32] = { val: 0, }
  let seen_addr : Ref[UInt64] = { val: 0UL, }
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

///|
test "cancellable & fixed bytes keep_alive" {
  let base_objs = live_gobjects()
  let base_closures = live_closures()
  fn scope() -> Unit raise {
    let c = new_cancellable()
    assert_eq(c.type_name(), "GCancellable")
    let cancelled : Ref[Int32] = { val: 0, }
    let sid = connect_void(c, "cancelled", fn() { cancelled.val += 1 })
    assert_true(sid.is_valid())
    cancel_cancellable(c)
    assert_eq(cancelled.val, 1)
    disconnect(c, sid)
    let buf : FixedArray[Byte] = [b'a', b'b', b'c']
    keep_alive_fixed_bytes(buf)
  }
  scope()
  assert_eq(live_closures(), base_closures)
  assert_eq(live_gobjects(), base_objs)
}

///|
test "signals: on_dispose_weak, with_signal, with_signal_blocked, 0 leaks" {
  let base_objs = live_gobjects()
  let base_closures = live_closures()
  let disposed : Ref[Int32] = { val: 0, }
  fn run_weak_scope() -> Unit raise {
    let o = new_object(g_object_type()).unwrap()
    on_dispose_weak(o, fn() { disposed.val += 1 })
    assert_eq(disposed.val, 0)
    keep_alive_gobject(o)
  }
  run_weak_scope()
  drain_deferred_releases()
  assert_eq(disposed.val, 1)
  assert_eq(live_closures(), base_closures)
  assert_eq(live_gobjects(), base_objs)

  let action = new_action("with-sig")
  let hits : Ref[Int32] = { val: 0, }
  let id = connect_pointer(action, "activate", fn(_p) { hits.val += 1 })
  with_signal(action, id, fn() raise {
    assert_true(is_connected(action, id))
    g_action_activate(action)
    assert_eq(hits.val, 1)
    with_signal_blocked(action, id, fn() raise {
      g_action_activate(action)
      assert_eq(hits.val, 1)
    })
    g_action_activate(action)
    assert_eq(hits.val, 2)
  })
  assert_true(!is_connected(action, id))
  g_action_activate(action)
  assert_eq(hits.val, 2)
  keep_alive_gobject(action)
  assert_eq(live_closures(), base_closures)
  assert_eq(live_gobjects(), base_objs)
}

///|
fn connect_notify_weak_helper(
  source : GObjectHandle,
  fired : Ref[Int32],
) -> SignalHandlerId raise {
  let target = TObj(new_object(g_object_type()).unwrap())
  let id = connect_notify_weak(source, "enabled", target, fn(_t) {
    fired.val += 1
  })
  assert_true(id.is_valid())
  set_property_bool(source, "enabled", false)
  assert_eq(fired.val, 1)
  keep_alive_gobject(IsGObject::as_gobject(target))
  id
}

///|
fn emit_object_added(server : GObjectHandle, skel : GObjectHandle) -> Unit {
  let mgr_ty = GType::from_name("GDBusObjectManager").unwrap().raw()
  let sig_id = g_signal_lookup_raw(b"object-added\x00", mgr_ty)
  let v0 : FixedArray[UInt64] = [0UL, 0UL, 0UL]
  let v1 : FixedArray[UInt64] = [0UL, 0UL, 0UL]
  let _ = g_value_init_raw(
    v0,
    GType::from_name("GDBusObjectManagerServer").unwrap().raw(),
  )
  g_value_set_object_raw(v0, server.addr())
  let _ = g_value_init_raw(
    v1,
    GType::from_name("GDBusObjectSkeleton").unwrap().raw(),
  )
  g_value_set_object_raw(v1, skel.addr())
  let vals : FixedArray[UInt64] = [v0[0], v0[1], v0[2], v1[0], v1[1], v1[2]]
  g_signal_emitv_raw(vals, sig_id, 0U, 0UL)
  g_value_unset_raw(v0)
  g_value_unset_raw(v1)
  keep_alive_gobject(server)
  keep_alive_gobject(skel)
}

///|
fn connect_object_weak_helper(
  server : GObjectHandle,
  fired : Ref[Int32],
  seen_obj_addr : Ref[UInt64],
) -> SignalHandlerId raise {
  let target = TObj(new_object(g_object_type()).unwrap())
  let id = connect_object_weak(server, "object-added", target, fn(_t, arg) {
    fired.val += 1
    match arg {
      Some(o) => seen_obj_addr.val = o.addr()
      None => ()
    }
  })
  assert_true(id.is_valid())
  let skel = wrap_raw_full(g_dbus_object_skeleton_new_raw(b"/org/mbt/Obj1\x00")).unwrap()
  emit_object_added(server, skel)
  assert_eq(fired.val, 1)
  assert_eq(seen_obj_addr.val, skel.addr())
  keep_alive_gobject(skel)
  keep_alive_gobject(IsGObject::as_gobject(target))
  id
}

///|
test "signals: connect_notify_weak and connect_object_weak auto-disconnect, 0 leaks" {
  let base_objs = live_gobjects()
  let base_closures = live_closures()

  fn run_notify() -> Unit raise {
    let source = new_action("notify-weak")
    let fired : Ref[Int32] = { val: 0, }
    let id = connect_notify_weak_helper(source, fired)
    assert_true(!is_connected(source, id))
    set_property_bool(source, "enabled", true)
    assert_eq(fired.val, 1)
    keep_alive_gobject(source)
  }
  run_notify()
  assert_eq(live_closures(), base_closures)
  assert_eq(live_gobjects(), base_objs)

  fn run_obj() -> Unit raise {
    let server = wrap_raw_full(
      g_dbus_object_manager_server_new_raw(b"/org/mbt\x00"),
    ).unwrap()
    let fired : Ref[Int32] = { val: 0, }
    let seen : Ref[UInt64] = { val: 0UL, }
    let id = connect_object_weak_helper(server, fired, seen)
    assert_true(!is_connected(server, id))
    let skel2 = wrap_raw_full(
      g_dbus_object_skeleton_new_raw(b"/org/mbt/Obj2\x00"),
    ).unwrap()
    emit_object_added(server, skel2)
    assert_eq(fired.val, 1)
    keep_alive_gobject(skel2)
    keep_alive_gobject(server)
  }
  run_obj()
  assert_eq(live_closures(), base_closures)
  assert_eq(live_gobjects(), base_objs)
}

///|
test "signals: shared linux_sig_connect_* pass wrapped self" {
  let src_ty = void_signal_source_type()
  let base_objs = live_gobjects()
  let base_closures = live_closures()
  fn run() -> Unit raise {
    let src = new_object(src_ty).unwrap()
    let seen_self : Ref[UInt64] = { val: 0UL, }
    let raw_id = linux_sig_connect_void_test_ffi(
      src,
      "ping",
      fn(g, s) { g(adopt_gobject(s).unwrap()) },
      fn(s) { seen_self.val = s.addr() },
      false,
    )
    let id = SignalHandlerId::from_raw(raw_id)
    assert_true(id.is_valid())
    emit_void(src, "ping")
    assert_eq(seen_self.val, src.addr())
    disconnect(src, id)

    let store = wrap_raw_full(g_list_store_new(g_object_type().raw())).unwrap()
    let item = new_object(g_object_type()).unwrap()
    let got_log : Array[(UInt64, UInt32, UInt32, UInt32)] = []
    let raw_id2 = linux_sig_connect_void_u32_u32_u32_test_ffi(
      store,
      "items-changed",
      fn(g, s, p, r, a) { g(adopt_gobject(s).unwrap(), p, r, a) },
      fn(s, p, r, a) { got_log.push((s.addr(), p, r, a)) },
      false,
    )
    let id2 = SignalHandlerId::from_raw(raw_id2)
    assert_true(id2.is_valid())
    g_list_store_append(store, item)
    assert_eq(got_log, [(store.addr(), 0U, 0U, 1U)])
    disconnect(store, id2)
  }
  run()
  assert_eq(live_closures(), base_closures)
  assert_eq(live_gobjects(), base_objs)
}

///|
test "subclass: on_init, on_dispose, on_finalize, implement_list_model, 0 leaks" {
  let items : Array[GObjectHandle] = [
    new_object(g_object_type()).unwrap(),
    new_object(g_object_type()).unwrap(),
  ]
  let init_log : Array[UInt64] = []
  let dispose_log : Array[UInt64] = []
  let finalize_log : Array[UInt64] = []

  let ty = match GType::from_name("MbtTestListModel") {
    Some(t) => t
    None =>
      SubclassBuilder::new("MbtTestListModel", g_object_type())
      .on_init(fn(h) { init_log.push(h.addr()) })
      .on_dispose(fn(h) { dispose_log.push(h.addr()) })
      .on_finalize(fn(raw) { finalize_log.push(raw) })
      .implement_list_model(
        g_object_type(),
        fn(_model) { items.length().reinterpret_as_uint() },
        fn(_model, pos) {
          let i = pos.reinterpret_as_int()
          if i >= 0 && i < items.length() {
            Some(items[i])
          } else {
            None
          }
        },
      )
      .register()
  }
  assert_true(!ty.is_invalid())

  let before_objs = live_gobjects()
  let before_closures = live_closures()

  fn run_model() -> UInt64 raise {
    let model = new_object(ty).unwrap()
    let raw_addr = model.addr()
    assert_eq(init_log, [raw_addr])
    assert_eq(g_list_model_get_item_type_raw(raw_addr), g_object_type().raw())
    assert_eq(g_list_model_get_n_items_raw(raw_addr), 2U)

    let got0 = wrap_raw_full(g_list_model_get_item_raw(raw_addr, 0U)).unwrap()
    assert_eq(got0.addr(), items[0].addr())
    let got2 = wrap_raw_full(g_list_model_get_item_raw(raw_addr, 2U))
    assert_true(got2 is None)

    let changes : Array[(UInt32, UInt32, UInt32)] = []
    let sid = connect_u32_u32_u32(model, "items-changed", fn(p, r, a) {
      changes.push((p, r, a))
    })
    assert_true(sid.is_valid())
    list_model_items_changed(model, 1U, 0U, 2U)
    assert_eq(changes, [(1U, 0U, 2U)])
    disconnect(model, sid)

    keep_alive_gobject(got0)
    keep_alive_gobject(model)
    raw_addr
  }

  let addr = run_model()
  drain_deferred_releases()
  assert_eq(dispose_log, [addr])
  assert_eq(finalize_log, [addr])
  assert_eq(live_gobjects(), before_objs)
  assert_eq(live_closures(), before_closures)
}

///|
test "gerror: domain / is_cancelled / is_timeout / is_unavailable (L5)" {
  let c = GError::new("g-io-error-quark", 19, "cancelled")
  assert_eq(c.domain(), "g-io-error-quark")
  assert_true(c.quark() != 0U)
  assert_true(c.is_cancelled() && !c.is_timeout() && !c.is_unavailable())
  assert_true(GError::new("g-io-error-quark", 24, "t").is_timeout())
  assert_true(GError::new("g-dbus-error-quark", 12, "t").is_timeout())
  assert_true(GError::new("g-io-error-quark", 15, "n").is_unavailable())
  assert_true(GError::new("g-dbus-error-quark", 2, "svc").is_unavailable())
  assert_true(!GError::new("g-file-error-quark", 4, "x").is_unavailable())
  assert_eq(c.to_string(), "g-io-error-quark (19): cancelled")
}

///|
test "subscription: signal to_subscription, idempotent cancel, on_timeout (L9)" {
  let a = new_object(g_object_type()).unwrap()
  let hits : Ref[Int32] = { val: 0, }
  let sub = connect_pointer(a, "notify::x", fn(_p) { hits.val += 1 }).to_subscription(
    a,
  )
  assert_true(sub.is_active())
  sub.cancel()
  sub.cancel()
  assert_true(!sub.is_active())
  let ticks : Ref[Int32] = { val: 0, }
  let t = on_timeout(1, fn() { ticks.val += 1 })
  let mut spins = 0
  while ticks.val < 3 && spins < 200 {
    main_run_for(5U)
    spins += 1
  }
  assert_true(ticks.val >= 3)
  t.cancel()
  assert_true(!t.is_active())
  let frozen = ticks.val
  main_run_for(20U)
  assert_eq(ticks.val, frozen)
  let once = on_timeout(1, fn() { ticks.val += 100 }, once=true)
  main_run_for(30U)
  assert_true(!once.is_active())
  once.cancel()
  keep_alive_gobject(a)
}

///|
test "weak: typed WeakRef[T] (L10)" {
  let o = new_object(g_object_type()).unwrap()
  let w : WeakRef[GObjectHandle] = WeakRef::new(o)
  assert_true(w.get() is Some(_))
  keep_alive_gobject(o)
}

///|
test "subscription: empty and combine" {
  let empty = Subscription::empty()
  assert_true(!empty.is_active())
  empty.cancel()
  assert_true(!empty.is_active())

  let empty_combined = Subscription::combine([])
  assert_true(!empty_combined.is_active())
  empty_combined.cancel()
  assert_true(!empty_combined.is_active())

  let c1 : Ref[Int32] = { val: 0, }
  let a1 : Ref[Bool] = { val: true, }
  let s1 = Subscription::new(
    fn() {
      c1.val += 1
      a1.val = false
    },
    is_active=fn() { a1.val },
  )
  let c2 : Ref[Int32] = { val: 0, }
  let a2 : Ref[Bool] = { val: true, }
  let s2 = Subscription::new(
    fn() {
      c2.val += 1
      a2.val = false
    },
    is_active=fn() { a2.val },
  )
  let combined = Subscription::combine([empty, s1, s2])
  assert_true(combined.is_active())
  s1.cancel()
  assert_eq(c1.val, 1)
  assert_true(combined.is_active())
  combined.cancel()
  combined.cancel()
  assert_true(!combined.is_active())
  assert_eq(c1.val, 1)
  assert_eq(c2.val, 1)
  assert_true(!s1.is_active())
  assert_true(!s2.is_active())
}

///|
test "waker: coalescing, re-wake, close, and to_subscription, 0 leaks" {
  let base_closures = live_closures()
  let hits : Ref[Int32] = { val: 0, }
  let waker = MainLoopWaker::new(fn() { hits.val += 1 })
  assert_true(waker.is_active())

  for _ in 0..<100 {
    waker.wake()
  }
  let _ = main_iterate_pending()
  assert_eq(hits.val, 1)

  waker.wake()
  pump_glib_events_ms(0)
  assert_eq(hits.val, 2)

  // wake() followed by close() before iteration suppresses firing
  waker.wake()
  waker.close()
  waker.close()
  assert_true(!waker.is_active())
  waker.wake()
  let _ = main_iterate_pending()
  assert_eq(hits.val, 2)

  // to_subscription delegates cancel -> close and is_active
  let hits2 : Ref[Int32] = { val: 0, }
  let waker2 = MainLoopWaker::new(fn() { hits2.val += 1 })
  let sub = waker2.to_subscription()
  assert_true(sub.is_active())
  waker2.wake()
  let _ = main_iterate_pending()
  assert_eq(hits2.val, 1)
  sub.cancel()
  assert_true(!sub.is_active())
  assert_true(!waker2.is_active())
  waker2.wake()
  let _ = main_iterate_pending()
  assert_eq(hits2.val, 1)

  assert_eq(live_closures(), base_closures)
}

///|
extern "C" fn linux_live_weak_watches_ffi() -> Int32 = "linux_live_weak_watches"

///|
test "weak signal: manual disconnect, with_signal, target dispose, source dispose, 0 watch leaks" {
  let base_objs = live_gobjects()
  let base_cls = live_closures()
  let base_watches = linux_live_weak_watches_ffi()

  fn run_tests() -> Unit raise {
    let src = new_object(g_object_type()).unwrap()
    let tgt = new_object(g_object_type()).unwrap()

    // 1. connect_notify_weak + manual disconnect frees watch & weak refs
    let sid1 = connect_notify_weak(src, "x", tgt, fn(_t) { () })
    assert_true(sid1.is_valid())
    assert_eq(linux_live_weak_watches_ffi(), base_watches + 1)
    disconnect(src, sid1)
    assert_true(!is_connected(src, sid1))
    assert_eq(linux_live_weak_watches_ffi(), base_watches)

    // 2. with_signal cleans up weak watch on scope exit
    let sid2 = connect_notify_weak(src, "x", tgt, fn(_t) { () })
    assert_eq(linux_live_weak_watches_ffi(), base_watches + 1)
    with_signal(src, sid2, fn() raise {
      assert_true(is_connected(src, sid2))
      assert_eq(linux_live_weak_watches_ffi(), base_watches + 1)
    })
    assert_true(!is_connected(src, sid2))
    assert_eq(linux_live_weak_watches_ffi(), base_watches)

    // 3. Repeated connect_*_weak + manual disconnect on long-lived source/target: 0 leaks
    for _ in 0..<500 {
      let sid = connect_notify_weak(src, "x", tgt, fn(_t) { () })
      disconnect(src, sid)
    }
    assert_eq(linux_live_weak_watches_ffi(), base_watches)

    // 4. Target disposed first disconnects handler and frees watch
    let sid_tgt_gone : Ref[SignalHandlerId] = {
      val: SignalHandlerId::from_raw(0UL),
    }
    fn bind_ephemeral_target() -> Unit raise {
      let ephem = new_object(g_object_type()).unwrap()
      let sid = connect_notify_weak(src, "x", ephem, fn(_t) { () })
      sid_tgt_gone.val = sid
      assert_eq(linux_live_weak_watches_ffi(), base_watches + 1)
      keep_alive_gobject(ephem)
    }
    bind_ephemeral_target()
    assert_true(!is_connected(src, sid_tgt_gone.val))
    assert_eq(linux_live_weak_watches_ffi(), base_watches)

    // 5. Source disposed first frees watch and unrefs target weak ref
    fn bind_ephemeral_source() -> Unit raise {
      let ephem_src = new_object(g_object_type()).unwrap()
      let sid = connect_notify_weak(ephem_src, "x", tgt, fn(_t) { () })
      assert_true(sid.is_valid())
      assert_eq(linux_live_weak_watches_ffi(), base_watches + 1)
      keep_alive_gobject(ephem_src)
    }
    bind_ephemeral_source()
    assert_eq(linux_live_weak_watches_ffi(), base_watches)

    keep_alive_gobject(src)
    keep_alive_gobject(tgt)
  }

  run_tests()
  assert_eq(linux_live_weak_watches_ffi(), base_watches)
  assert_eq(live_gobjects(), base_objs)
  assert_eq(live_closures(), base_cls)
}

///|
extern "C" fn linux_stress_call_raw_hook_on_thread_ffi(
  fn_addr : UInt64,
  user_data : UInt64,
  times : Int32,
) -> Int32 = "linux_stress_call_raw_hook_on_thread"

///|
extern "C" fn linux_stress_iterate_default_on_thread_ffi() -> Int32 = "linux_stress_iterate_default_on_thread"

///|
test "zero-GIL: MainLoopWaker, idle_add, timeout_add register no GIL source" {
  let _ = main_iterate_pending()
  let base_sources = gil_source_count()
  let base_closures = live_closures()
  let base_violations = affinity_violation_count()
  let hits : Ref[Int32] = { val: 0, }
  let waker = MainLoopWaker::new(fn() { hits.val += 1 })
  assert_eq(gil_source_count(), base_sources)
  waker.wake()
  assert_eq(gil_source_count(), base_sources)
  let _ = main_iterate_pending()
  assert_eq(hits.val, 1)

  // Raw C trampoline from a plain pthread (hermes set_wakeup_raw shape).
  let fn_addr = MainLoopWaker::wake_raw_fn_addr()
  assert_true(fn_addr != 0UL)
  let raw = waker.retain_raw()
  assert_true(raw != 0UL)
  assert_eq(linux_stress_call_raw_hook_on_thread_ffi(fn_addr, raw, 100), 0)
  assert_eq(gil_source_count(), base_sources)
  let _ = main_iterate_pending()
  assert_eq(hits.val, 2) // 100 foreign wakes coalesced into one
  waker.close()
  assert_eq(linux_stress_call_raw_hook_on_thread_ffi(fn_addr, raw, 10), 0)
  let _ = main_iterate_pending()
  assert_eq(hits.val, 2) // closed: raw wakes are no-ops
  MainLoopWaker::release_raw(raw)

  // MainOnly idle / timeout sources.
  let ran : Ref[Int32] = { val: 0, }
  let _ = idle_add(fn() {
    ran.val += 1
    false
  })
  let tid = timeout_add(1000U, fn() { true })
  assert_eq(gil_source_count(), base_sources)
  let _ = main_iterate_pending()
  assert_eq(ran.val, 1)
  assert_true(source_remove(tid))
  assert_eq(gil_source_count(), base_sources)
  assert_eq(live_closures(), base_closures)
  assert_eq(affinity_violation_count(), base_violations)
}

///|
test "zero-GIL: MainOnly callback dispatched off the home thread is a counted violation" {
  let _ = main_iterate_pending()
  // Earlier tests leave permanent AnyThread sources (registered subclass
  // vfuncs, live signal handlers); with any source live the GIL protocol is
  // active and an off-home dispatch is serialized, so it is NOT a violation.
  let sources = gil_source_count()
  let base_violations = affinity_violation_count()
  let ran : Ref[Int32] = { val: 0, }
  let _ = idle_add(fn() {
    ran.val += 1
    false
  })
  // Misuse: a foreign pthread iterates the default GMainContext while home
  // is parked in pthread_join (no concurrent MoonBit), so this is observable.
  assert_true(linux_stress_iterate_default_on_thread_ffi() >= 1)
  assert_eq(ran.val, 1)
  let expected = if sources == 0L { 1L } else { 0L }
  assert_eq(affinity_violation_count(), base_violations + expected)
  // The closure release from that thread was deferred to home; drain it.
  let _ = main_iterate_pending()
  drain_deferred_releases()
}
