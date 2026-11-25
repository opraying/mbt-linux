///|
/// - **Overlay**: raii-async
///
/// Hand-written GStreamer initialization helpers (`gst_init` / `gst_init_check`).

///|
extern "C" fn c_gst_init_void() -> Unit = "mbt_gst_init_void"

///|
extern "C" fn c_gst_init_check() -> Bool = "mbt_gst_init_check"

///|
/// Initializes GStreamer (`gst_init(NULL, NULL)`). Safe to call multiple times.
pub fn init_() -> Unit {
  c_gst_init_void()
}

///|
/// Initializes GStreamer, raising `@LinuxRuntime.GError` if initialization fails.
pub fn init_check() -> Bool raise @LinuxRuntime.GError {
  let ok = c_gst_init_check()
  @LinuxRuntime.check_gerror()
  ok
}

///|
/// Bridge `GstBus` `"message"` (or `"message::<detail>"`) signals into an
/// `AsyncQueue[Message]`. Automatically enables a signal watch on `self` and
/// closes the queue when `self` is disposed.
pub fn Bus::messages_stream(
  self : Bus,
  detail? : String,
  capacity? : Int,
) -> (@LinuxRuntime.AsyncQueue[Message], @LinuxRuntime.SignalHandlerId) {
  let q : @LinuxRuntime.AsyncQueue[Message] = match capacity {
    Some(cap) => @LinuxRuntime.AsyncQueue::discard_oldest(cap)
    None => @LinuxRuntime.AsyncQueue::unbounded()
  }
  self.add_signal_watch()
  let sid = self.connect_message(detail?, fn(_bus, msg) {
    ignore(try { q.try_put(msg) } catch { _ => false })
  })
  @LinuxRuntime.on_dispose_weak(self, fn() { q.close() })
  (q, sid)
}

///|
/// Asynchronously wait until `self`'s bus receives EOS, or raise `@LinuxRuntime.GError`
/// if an error message is posted.
pub async fn Element::wait_eos_async(
  self : Element,
) -> Unit raise @LinuxRuntime.GError {
  let bus = match self.bus() {
    Some(b) => b
    None =>
      raise @LinuxRuntime.GError::new(
        "gst-bus-error",
        0,
        "Element has no GstBus",
      )
  }
  bus.add_signal_watch()
  defer bus.remove_signal_watch()
  let cond = @LinuxRuntime.AsyncCond::new()
  let done : Ref[Bool] = { val: false }
  let err_msg : Ref[String?] = { val: None }
  let sid_eos = bus.connect_message(detail="eos", fn(_b, _msg) {
    done.val = true
    cond.broadcast()
  })
  let sid_err = bus.connect_message(detail="error", fn(_b, msg) {
    let detail = match msg.structure() {
      Some(st) => st.to_string()
      None => "GStreamer pipeline error"
    }
    err_msg.val = Some(detail)
    done.val = true
    cond.broadcast()
  })
  defer {
    @LinuxRuntime.disconnect(bus, sid_eos)
    @LinuxRuntime.disconnect(bus, sid_err)
  }
  while !done.val {
    cond.wait()
  }
  match err_msg.val {
    Some(msg) =>
      raise @LinuxRuntime.GError::new(
        "gst-error",
        1,
        msg,
      )
    None => ()
  }
}

///|
#borrow(buf, out_ok)
extern "C" fn c_gst_buffer_map_read(
  buf : @LinuxRuntime.BoxedHandle,
  out_ok : FixedArray[Int],
) -> Bytes = "mbt_gst_buffer_map_read"

///|
/// Map `self` read-only (`GST_MAP_READ`), copy its bytes into `Bytes`, and unmap.
pub fn Buffer::map_read(self : Buffer) -> Bytes? {
  let h = self.as_boxed()
  let ok : FixedArray[Int] = [0]
  let b = c_gst_buffer_map_read(h, ok)
  @LinuxRuntime.keep_alive_boxed(h)
  if ok[0] != 0 {
    Some(b)
  } else {
    None
  }
}