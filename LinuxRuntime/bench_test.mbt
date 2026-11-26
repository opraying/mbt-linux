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
extern "C" fn bench_action_activate_raw(
  action : UInt64,
  param : UInt64,
) -> Unit = "g_action_activate"

///|
extern "C" fn bench_wrap_full(raw : UInt64) -> @LinuxRuntime.NullableHandle = "linux_wrap_gobject_full"

///|
fn bench_iters(large : Int32) -> Int32 {
  if bench_getenv(b"LINUX_BENCH\x00") != 0UL {
    large
  } else {
    100
  }
}

///|
fn report_bench(label : String, iters : Int32, elapsed_us : Int64) -> Unit {
  if bench_getenv(b"LINUX_BENCH\x00") != 0UL {
    let ns_op = elapsed_us.to_double() * 1000.0 / iters.to_double()
    println(
      "  bench \{label}: \{iters} iters in \{elapsed_us} us (\{ns_op} ns/op)",
    )
  }
}

///|
test "bench: utf8 round-trip, GObject lifecycle, property, signal emit, GError check" {
  let n_str = bench_iters(200000)
  let t0 = bench_now_ns()
  let mut acc = 0
  for i in 0..<n_str {
    let s = @LinuxRuntime.string_from_utf8(
      @LinuxRuntime.utf8_bytes("org.opraying.linux.Widget"),
    )
    acc += s.length() + (i & 1)
  }
  let t1 = bench_now_ns()
  assert_true(acc > 0)
  report_bench("ascii_utf8_roundtrip", n_str, t1 - t0)

  let n_uni = bench_iters(100000)
  let u0 = bench_now_ns()
  let mut uacc = 0
  for i in 0..<n_uni {
    let s = @LinuxRuntime.string_from_utf8(
      @LinuxRuntime.utf8_bytes("MoonBit GTK 4 你好 🚀"),
    )
    uacc += s.length() + (i & 1)
  }
  let u1 = bench_now_ns()
  assert_true(uacc > 0)
  report_bench("unicode_utf8_roundtrip", n_uni, u1 - u0)

  let obj = @LinuxRuntime.adopt_gobject(
    bench_wrap_full(bench_action_new(b"bench\x00", 0UL)),
  ).unwrap()
  let n_prop = bench_iters(200000)
  let p0 = bench_now_ns()
  let mut pacc = 0
  for i in 0..<n_prop {
    @LinuxRuntime.set_property_bool(obj, "enabled", (i & 1) == 0)
    if @LinuxRuntime.get_property_bool(obj, "enabled") {
      pacc += 1
    }
  }
  let p1 = bench_now_ns()
  assert_true(pacc >= 0)
  report_bench("gobject_prop_bool_rw", n_prop, p1 - p0)

  @LinuxRuntime.set_property_bool(obj, "enabled", true)
  let n_sig = bench_iters(200000)
  let fired : Ref[Int32] = { val: 0, }
  let sid = @LinuxRuntime.connect_pointer(obj, "activate", fn(_p) {
    fired.val += 1
  })
  let s0 = bench_now_ns()
  let raw_obj = obj.addr()
  for _ in 0..<n_sig {
    bench_action_activate_raw(raw_obj, 0UL)
  }
  @LinuxRuntime.keep_alive_gobject(obj)
  let s1 = bench_now_ns()
  @LinuxRuntime.disconnect(obj, sid)
  assert_eq(fired.val, n_sig)
  report_bench("signal_emit_activate", n_sig, s1 - s0)

  let n_err = bench_iters(500000)
  let e0 = bench_now_ns()
  for _ in 0..<n_err {
    @LinuxRuntime.check_gerror()
  }
  let e1 = bench_now_ns()
  report_bench("gerror_check_happy", n_err, e1 - e0)
}

///|
#borrow(obj, name, closure)
extern "C" fn bench_sig_connect_void_ffi(
  obj : @LinuxRuntime.GObjectHandle,
  name : String,
  invoke : FuncRef[
    ((@LinuxRuntime.GObjectHandle) -> Unit, @LinuxRuntime.NullableHandle) -> Unit,
  ],
  closure : (@LinuxRuntime.GObjectHandle) -> Unit,
  after : Bool,
) -> UInt64 = "linux_sig_connect_void"

///|
fn bench_gobject_type() -> @LinuxRuntime.GType {
  @LinuxRuntime.GType::from_name("GObject").unwrap()
}

///|
fn bench_void_signal_source_type() -> @LinuxRuntime.GType {
  match @LinuxRuntime.GType::from_name("MbtBenchVoidSignalSource") {
    Some(t) => t
    None =>
      @LinuxRuntime.SubclassBuilder::new(
        "MbtBenchVoidSignalSource",
        bench_gobject_type(),
      )
      .add_void_signal("ping")
      .register()
  }
}

///|
priv struct BenchObj(@LinuxRuntime.GObjectHandle)

///|
impl @LinuxRuntime.IsGObject for BenchObj with fn as_gobject(self) {
  self.0
}

///|
impl @LinuxRuntime.GObjectClass for BenchObj with fn from_gobject(h) {
  BenchObj(h)
}

///|
impl @LinuxRuntime.GObjectClass for BenchObj with fn static_gtype() {
  bench_gobject_type()
}

///|
fn bench_weak_step(
  src : @LinuxRuntime.GObjectHandle,
  gobj_ty : @LinuxRuntime.GType,
  fired : Ref[Int32],
) -> Unit {
  let target = BenchObj(@LinuxRuntime.new_object(gobj_ty).unwrap())
  let id = @LinuxRuntime.connect_void_weak(src, "ping", target, fn(_t) {
    fired.val += 1
  })
  @LinuxRuntime.emit_void(src, "ping")
  @LinuxRuntime.disconnect(src, id)
  @LinuxRuntime.keep_alive_gobject(target.0)
}

///|
test "bench: shared trampoline void emit" {
  let src = @LinuxRuntime.new_object(bench_void_signal_source_type()).unwrap()
  let n_emit = bench_iters(200000)

  let fired_shared : Ref[Int32] = { val: 0, }
  let raw_id = bench_sig_connect_void_ffi(
    src,
    "ping",
    fn(g, s) { g(@LinuxRuntime.adopt_gobject(s).unwrap()) },
    fn(_s) { fired_shared.val += 1 },
    false,
  )
  let shared_id = @LinuxRuntime.SignalHandlerId::from_raw(raw_id)
  assert_true(shared_id.is_valid())
  let t0 = bench_now_ns()
  for _ in 0..<n_emit {
    @LinuxRuntime.emit_void(src, "ping")
  }
  let t1 = bench_now_ns()
  @LinuxRuntime.disconnect(src, shared_id)
  assert_eq(fired_shared.val, n_emit)
  report_bench("shared_sig_void_emit", n_emit, t1 - t0)

  let fired_void : Ref[Int32] = { val: 0, }
  let void_id = @LinuxRuntime.connect_void(src, "ping", fn() {
    fired_void.val += 1
  })
  assert_true(void_id.is_valid())
  let t2 = bench_now_ns()
  for _ in 0..<n_emit {
    @LinuxRuntime.emit_void(src, "ping")
  }
  let t3 = bench_now_ns()
  @LinuxRuntime.disconnect(src, void_id)
  @LinuxRuntime.keep_alive_gobject(src)
  assert_eq(fired_void.val, n_emit)
  report_bench("connect_void_emit", n_emit, t3 - t2)
}

///|
test "bench: weak connect lifecycle" {
  let gobj_ty = bench_gobject_type()
  let src = @LinuxRuntime.new_object(bench_void_signal_source_type()).unwrap()
  let n_weak = bench_iters(20000)
  let fired : Ref[Int32] = { val: 0, }
  let t0 = bench_now_ns()
  for _ in 0..<n_weak {
    bench_weak_step(src, gobj_ty, fired)
  }
  let t1 = bench_now_ns()
  @LinuxRuntime.keep_alive_gobject(src)
  assert_eq(fired.val, n_weak)
  report_bench("weak_connect_lifecycle", n_weak, t1 - t0)
}

///|
test "bench: keep_alive_fixed_bytes" {
  let buf : FixedArray[Byte] = FixedArray::make(4096, b'x')
  let n_ka = bench_iters(500000)
  let t0 = bench_now_ns()
  for _ in 0..<n_ka {
    @LinuxRuntime.keep_alive_fixed_bytes(buf)
  }
  let t1 = bench_now_ns()
  assert_eq(buf[0], b'x')
  report_bench("keep_alive_fixed_bytes", n_ka, t1 - t0)
}
