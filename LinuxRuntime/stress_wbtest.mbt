///|
extern "C" fn linux_stress_bg_decref_ffi(
  threads : Int32,
  items : Int32,
) -> Unit = "linux_stress_bg_decref"

///|
extern "C" fn linux_stress_bg_wakeup_ffi(
  threads : Int32,
  count : Int32,
) -> Unit = "linux_stress_bg_wakeup"

///|
extern "C" fn linux_current_rss_kb_ffi() -> Int64 = "linux_current_rss_kb"

///|
#borrow(name)
extern "C" fn stress_getenv_ffi(name : Bytes) -> UInt64 = "g_getenv"

///|
test "stress: concurrent worker-thread deferred decref + wakeup with 0 leaks" {
  let before_obj = live_gobjects()
  let before_cls = live_closures()
  linux_stress_bg_decref_ffi(4, 500)
  linux_stress_bg_wakeup_ffi(4, 500)
  let _ = main_iterate_pending()
  pump_glib_events_ms(0)
  assert_eq(live_gobjects(), before_obj)
  assert_eq(live_closures(), before_cls)
}

///|
test "stress: 100k object/string/signal churn keeps flat RSS and 0 leaks" {
  let before_obj = live_gobjects()
  let before_box = live_boxed()
  let before_cls = live_closures()
  let ty = GType::from_name("GObject").unwrap()
  // Warmup
  for _ in 0..<2000 {
    let o = new_object(ty).unwrap()
    keep_alive_gobject(o)
  }
  let rss_after_warmup = linux_current_rss_kb_ffi()
  for i in 0..<100000 {
    let o = new_object(ty).unwrap()
    let _ = o.type_name()
    keep_alive_gobject(o)
    if i % 100 == 0 {
      let s = string_from_utf8(utf8_bytes("item-\{i}"))
      assert_true(s.has_prefix("item-"))
    }
  }
  let _ = main_iterate_pending()
  let rss_after_load = linux_current_rss_kb_ffi()
  assert_eq(live_gobjects(), before_obj)
  assert_eq(live_boxed(), before_box)
  assert_eq(live_closures(), before_cls)
  if stress_getenv_ffi(b"LINUX_SANITIZE\x00") == 0UL &&
    rss_after_warmup > 0L &&
    rss_after_load > 0L {
    let growth_kb = rss_after_load - rss_after_warmup
    assert_true(growth_kb < 16384L)
  }
}
