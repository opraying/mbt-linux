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
extern "C" fn linux_stress_waker_start_bg_ffi(
  raw_addr : UInt64,
  threads : Int32,
  wakes : Int32,
) -> UInt64 = "linux_stress_waker_start_bg"

///|
extern "C" fn linux_stress_waker_join_ffi(handle : UInt64) -> Unit = "linux_stress_waker_join"

///|
#borrow(path)
extern "C" fn linux_stress_pty_gil_write_bg_ffi(path : String) -> UInt64 = "linux_stress_pty_gil_write_bg"

///|
extern "C" fn linux_stress_pty_gil_join_ffi(handle : UInt64) -> Unit = "linux_stress_pty_gil_join"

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

///|
test "stress: MainLoopWaker cross-thread wake_raw vs close and GC with 0 leaks" {
  let before_cls = live_closures()
  let woke : Ref[Int32] = { val: 0, }

  // 1. Race background wake_raw threads against explicit close()
  fn race_close() -> Unit raise {
    let w = MainLoopWaker::new(fn() { woke.val += 1 })
    let raw = w.retain_raw()
    assert_true(raw != 0UL)
    let grp = linux_stress_waker_start_bg_ffi(raw, 4, 400)
    assert_true(grp != 0UL)
    for _ in 0..<20 {
      let _ = main_iterate_pending()
    }
    w.close()
    assert_true(!w.is_active())
    MainLoopWaker::wake_raw(raw)
    MainLoopWaker::release_raw(raw)
    linux_stress_waker_join_ffi(grp)
  }

  race_close()
  let _ = main_iterate_pending()
  drain_deferred_releases()
  assert_eq(live_closures(), before_cls)

  // 2. Race background wake_raw threads against unclosed GC finalization
  fn race_gc() -> UInt64 {
    let w = MainLoopWaker::new(fn() { woke.val += 1 })
    let raw = w.retain_raw()
    let grp = linux_stress_waker_start_bg_ffi(raw, 4, 400)
    MainLoopWaker::release_raw(raw)
    // w drops out of scope without explicit close() while workers keep waking!
    grp
  }

  let grp2 = race_gc()
  let _ = main_iterate_pending()
  drain_deferred_releases()
  linux_stress_waker_join_ffi(grp2)
  let _ = main_iterate_pending()
  drain_deferred_releases()
  assert_eq(live_closures(), before_cls)
}

///|
test "stress: Posix blocking PtyMaster::read releases LinuxRuntime GIL for bg thread" {
  let before_cls = live_closures()
  let sub = on_timeout(5000, fn() { () }, once=true)
  let pty = @Posix.PtyMaster::open()
  let slave_path = pty.pts_name()
  let bg = linux_stress_pty_gil_write_bg_ffi(slave_path)
  assert_true(bg != 0UL)
  let buf : FixedArray[Byte] = FixedArray::make(16, b'\x00')
  let collected : Array[Byte] = []
  while collected.length() < 6 {
    let n = pty.read(buf)
    assert_true(n > 0)
    for i in 0..<n {
      collected.push(buf[i])
    }
  }
  assert_eq(Bytes::from_array(collected)[:6], b"gil-ok"[:])
  linux_stress_pty_gil_join_ffi(bg)
  pty.close()
  sub.cancel()
  let _ = main_iterate_pending()
  drain_deferred_releases()
  assert_eq(live_closures(), before_cls)
}
