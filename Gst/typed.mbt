///|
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
/// Initializes GStreamer, raising `@GtkRuntime.GError` if initialization fails.
pub fn init_check() -> Bool raise @GtkRuntime.GError {
  let ok = c_gst_init_check()
  @GtkRuntime.check_gerror()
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
) -> (@GtkRuntime.AsyncQueue[Message], @GtkRuntime.SignalHandlerId) {
  let q : @GtkRuntime.AsyncQueue[Message] = match capacity {
    Some(cap) => @GtkRuntime.AsyncQueue::discard_oldest(cap)
    None => @GtkRuntime.AsyncQueue::unbounded()
  }
  self.add_signal_watch()
  let sid = self.connect_message(detail?, fn(_bus, msg) {
    ignore(try { q.try_put(msg) } catch { _ => false })
  })
  @GtkRuntime.on_dispose_weak(self, fn() { q.close() })
  (q, sid)
}

///|
/// Asynchronously wait until `self`'s bus receives EOS, or raise `@GtkRuntime.GError`
/// if an error message is posted.
pub async fn Element::wait_eos_async(
  self : Element,
) -> Unit raise @GtkRuntime.GError {
  let bus = match self.get_bus() {
    Some(b) => b
    None =>
      raise @GtkRuntime.GError::Failed(
        domain=0U,
        domain_name="gst-bus-error",
        code=0,
        message="Element has no GstBus",
      )
  }
  bus.add_signal_watch()
  defer bus.remove_signal_watch()
  let cond = @GtkRuntime.AsyncCond::new()
  let done : Ref[Bool] = { val: false }
  let err_msg : Ref[String?] = { val: None }
  let sid_eos = bus.connect_message(detail="eos", fn(_b, _msg) {
    done.val = true
    cond.broadcast()
  })
  let sid_err = bus.connect_message(detail="error", fn(_b, msg) {
    let detail = match msg.get_structure() {
      Some(st) => st.to_string()
      None => "GStreamer pipeline error"
    }
    err_msg.val = Some(detail)
    done.val = true
    cond.broadcast()
  })
  defer {
    @GtkRuntime.disconnect(bus, sid_eos)
    @GtkRuntime.disconnect(bus, sid_err)
  }
  while !done.val {
    cond.wait()
  }
  match err_msg.val {
    Some(msg) =>
      raise @GtkRuntime.GError::Failed(
        domain=0U,
        domain_name="gst-error",
        code=1,
        message=msg,
      )
    None => ()
  }
}
