///|
/// White-box micro-benchmarks matching mbt-objc2/Objc2Runtime/bench_test.mbt.
/// Default `moon test` runs 100 iterations cleanly; set `LINUX_BENCH=1` for
/// 100,000–500,000 iteration ns/op measurements.

///|
#borrow(name)
extern "C" fn bench_getenv(name : Bytes) -> UInt64 = "g_getenv"

///|
extern "C" fn bench_now_ns() -> Int64 = "g_get_monotonic_time"

///|
#borrow(name)
extern "C" fn bench_action_new(name : Bytes, pt : UInt64) -> UInt64 = "g_simple_action_new"

///|
extern "C" fn bench_action_activate_raw(action : UInt64, param : UInt64) -> Unit = "g_action_activate"

///|
extern "C" fn bench_wrap_full(raw : UInt64) -> @GtkRuntime.NullableHandle = "linux_wrap_gobject_full"

///|
fn bench_iters(large : Int) -> Int {
  if bench_getenv(b"LINUX_BENCH\x00") != 0UL {
    large
  } else {
    100
  }
}

///|
fn report_bench(label : String, iters : Int, elapsed_us : Int64) -> Unit {
  if bench_getenv(b"LINUX_BENCH\x00") != 0UL {
    let ns_op = elapsed_us.to_double() * 1000.0 / iters.to_double()
    println("  bench \{label}: \{iters} iters in \{elapsed_us} us (\{ns_op} ns/op)")
  }
}

///|
test "bench: utf8 round-trip, GObject lifecycle, property, signal emit, GError check" {
  let n_str = bench_iters(200000)
  let t0 = bench_now_ns()
  let mut acc = 0
  for i in 0..<n_str {
    let s = @GtkRuntime.string_from_utf8(@GtkRuntime.utf8_bytes("org.opraying.linux.Widget"))
    acc += s.length() + (i & 1)
  }
  let t1 = bench_now_ns()
  assert_true(acc > 0)
  report_bench("ascii_utf8_roundtrip", n_str, t1 - t0)

  let n_uni = bench_iters(100000)
  let u0 = bench_now_ns()
  let mut uacc = 0
  for i in 0..<n_uni {
    let s = @GtkRuntime.string_from_utf8(@GtkRuntime.utf8_bytes("MoonBit GTK 4 你好 🚀"))
    uacc += s.length() + (i & 1)
  }
  let u1 = bench_now_ns()
  assert_true(uacc > 0)
  report_bench("unicode_utf8_roundtrip", n_uni, u1 - u0)

  let obj = @GtkRuntime.adopt_gobject(
    bench_wrap_full(bench_action_new(b"bench\x00", 0UL)),
  ).unwrap()
  let n_prop = bench_iters(200000)
  let p0 = bench_now_ns()
  let mut pacc = 0
  for i in 0..<n_prop {
    @GtkRuntime.set_property_bool(obj, "enabled", (i & 1) == 0)
    if @GtkRuntime.get_property_bool(obj, "enabled") {
      pacc += 1
    }
  }
  let p1 = bench_now_ns()
  assert_true(pacc >= 0)
  report_bench("gobject_prop_bool_rw", n_prop, p1 - p0)

  @GtkRuntime.set_property_bool(obj, "enabled", true)
  let n_sig = bench_iters(200000)
  let fired : Ref[Int] = { val: 0 }
  let sid = @GtkRuntime.connect_pointer(obj, "activate", fn(_p) {
    fired.val += 1
  })
  let s0 = bench_now_ns()
  let raw_obj = obj.addr()
  for _ in 0..<n_sig {
    bench_action_activate_raw(raw_obj, 0UL)
  }
  @GtkRuntime.keep_alive_gobject(obj)
  let s1 = bench_now_ns()
  @GtkRuntime.disconnect(obj, sid)
  assert_eq(fired.val, n_sig)
  report_bench("signal_emit_activate", n_sig, s1 - s0)

  let n_err = bench_iters(500000)
  let e0 = bench_now_ns()
  for _ in 0..<n_err {
    @GtkRuntime.check_gerror()
  }
  let e1 = bench_now_ns()
  report_bench("gerror_check_happy", n_err, e1 - e0)
}
