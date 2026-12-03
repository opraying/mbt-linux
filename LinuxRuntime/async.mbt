///|
extern "C" fn linux_is_main_thread_ffi() -> Int32 = "linux_is_main_thread"

///|
extern "C" fn linux_is_realtime_thread_ffi() -> Int32 = "linux_is_realtime_thread"

///|
extern "C" fn linux_glib_driver_wakeup_ffi() -> Unit = "linux_glib_driver_wakeup"

///|
extern "C" fn linux_glib_driver_poll_ffi(timeout_ms : Int32) -> Unit = "linux_glib_driver_poll"

///|
extern "C" fn linux_glib_driver_set_active_ffi(active : Int32) -> Unit = "linux_glib_driver_set_active"

///|
extern "C" fn linux_glib_driver_is_active_ffi() -> Int32 = "linux_glib_driver_is_active"

///|
extern "C" fn linux_async_consume_notify_ffi() -> Int32 = "linux_async_consume_notify"

///|
extern "C" fn linux_async_signal_notify_ffi() -> Unit = "linux_async_signal_notify"

///|
#borrow(closure)
extern "C" fn linux_dispatch_main_once_ffi(
  invoke : FuncRef[(() -> Unit) -> Unit],
  closure : () -> Unit,
) -> Unit = "linux_dispatch_main_once"

///|
/// Returns `true` when executing on the home/main thread.
pub fn is_main_thread() -> Bool {
  linux_is_main_thread_ffi() != 0
}

///|
/// Returns `true` when the calling thread runs under a real-time POSIX
/// scheduling policy (`SCHED_FIFO`, `SCHED_RR`, or Linux `SCHED_DEADLINE`).
/// Real-time audio/GStreamer threads must not enter the MoonBit GIL
/// (enforced when `LINUX_ABORT_ON_RT_GIL=1`).
pub fn is_realtime_thread() -> Bool {
  linux_is_realtime_thread_ffi() != 0
}

///|
/// Abort with `context` if called off the GTK/GLib main thread.
pub fn assert_main_thread(context : String) -> Unit {
  if !is_main_thread() {
    abort("\{context}: must be called on the GTK/GLib main thread")
  }
}

///|
/// Schedule `f` to execute once on GLib's default `GMainContext`
/// (`g_main_context_invoke_full`). Safe to call from any thread.
pub fn dispatch_main(f : () -> Unit) -> Unit {
  linux_dispatch_main_once_ffi(fn(g) { g() }, f)
}

///|
/// Run `f` on the GTK/GLib main thread and return its result. If already on the
/// main thread, runs synchronously; otherwise dispatches via
/// `dispatch_main` and waits on an `AsyncCond` woken with
/// `linux_async_signal_notify`.
pub async fn[T] run_on_main_async(f : () -> T) -> T noraise {
  if is_main_thread() {
    return f()
  }
  let cond = AsyncCond::new()
  let result : Ref[T?] = { val: None, }
  dispatch_main(fn() {
    result.val = Some(f())
    cond.signal()
    linux_async_signal_notify_ffi()
  })
  while result.val is None {
    cond.wait()
  }
  result.val.unwrap()
}

///|
/// Run a fallible `f` on the GTK/GLib main thread, propagating any raised error
/// back to the awaiting coroutine. If already on the main thread, runs
/// synchronously; otherwise dispatches via `dispatch_main` and waits on an
/// `AsyncCond` woken with `linux_async_signal_notify`.
pub async fn[T, E : Error] run_on_main_async_try(
  f : () -> T raise E,
) -> T raise E {
  if is_main_thread() {
    return f()
  }
  let cond = AsyncCond::new()
  let result : Ref[Result[T, E]?] = { val: None, }
  dispatch_main(fn() {
    result.val = Some(Ok(f()) catch { e => Err(e) })
    cond.signal()
    linux_async_signal_notify_ffi()
  })
  while result.val is None {
    cond.wait()
  }
  match result.val.unwrap() {
    Ok(v) => v
    Err(e) => raise e
  }
}

///|
/// Poll GLib's default `GMainContext` for at most `timeout_ms` milliseconds
/// (`0` = non-blocking flush, `< 0` = wait until an event or `g_main_context_wakeup`).
/// Also wakes any MoonBit `GioAsyncBox` / `NativeAsyncStream` waiters whose
/// background completions arrived.
pub fn pump_glib_events_ms(timeout_ms : Int32) -> Unit {
  linux_glib_driver_poll_ffi(timeout_ms)
  drain_async_notifications()
}

///|
/// `@external_loop_integration.ExternalEventLoop` adapter integrating GLib's
/// default `GMainContext` with `moonbitlang/core/async` so GTK 4 / Gio
/// callbacks, worker completions, and MoonBit `async fn` coroutines share
/// the main thread with zero-polling wakeup.
pub struct GLibMainLoopDriver {
  priv _unit : Unit
}

///|
pub fn GLibMainLoopDriver::new() -> GLibMainLoopDriver {
  { _unit: (), }
}

///|
pub impl @external_loop_integration.ExternalEventLoop for GLibMainLoopDriver with fn poll(
  _self,
  timeout?,
) {
  let ms = match timeout {
    Some(t) => t
    None => -1
  }
  linux_glib_driver_poll_ffi(ms)
  drain_async_notifications()
}

///|
pub impl @external_loop_integration.ExternalEventLoop for GLibMainLoopDriver with fn get_wakeup_callback_for_foreign_thread(
  _self,
) {
  fn() { linux_glib_driver_wakeup_ffi() }
}

///|
pub impl @external_loop_integration.ExternalEventLoop for GLibMainLoopDriver with fn terminate(
  _self,
) {
  linux_glib_driver_set_active_ffi(0)
  linux_glib_driver_poll_ffi(0)
  drain_async_notifications()
}

///|
pub extend GLibMainLoopDriver with @external_loop_integration.ExternalEventLoop::{
  poll,
  get_wakeup_callback_for_foreign_thread,
  terminate,
}

///|
/// Install `GLibMainLoopDriver` as `@async`'s external event loop before running
/// `async fn main`.
pub fn install_glib_driver() -> Unit {
  linux_glib_driver_set_active_ffi(1)
  @async.set_external_event_loop(GLibMainLoopDriver::new())
}

///|
/// Run a MoonBit `async` entry point integrated with GLib's default `GMainContext`.
pub fn run_async(main : async () -> Unit) -> Unit {
  if is_main_thread() {
    install_glib_driver()
  }
  @async.run_async_main(main)
}

///|
/// Run a MoonBit `async` entry point unconditionally integrating GLib's `GMainContext`.
pub fn run_async_with_glib(main : async () -> Unit) -> Unit {
  install_glib_driver()
  @async.run_async_main(main)
}

///|
/// Run a MoonBit `async` entry point that may raise `GError`, propagating any
/// error raised out to the synchronous caller.
pub fn try_run_async(main : async () -> Unit raise GError) -> Unit raise GError {
  let err : Ref[GError?] = { val: None, }
  run_async_with_glib(async fn() { main() catch { e => err.val = Some(e) } })
  match err.val {
    Some(e) => raise e
    None => ()
  }
}

///|
/// Suspend the current coroutine for `ms` milliseconds.
pub async fn sleep_ms(ms : Int32) -> Unit noraise {
  @async.sleep(ms)
}

///|
/// Yield execution of the current coroutine to other ready tasks.
pub async fn yield_now() -> Unit noraise {
  @async.pause()
}

///|
/// Run `f` with a timeout of `ms` milliseconds, returning `None` on timeout.
pub async fn[X] with_timeout_ms(ms : Int32, f : async () -> X) -> X? {
  @async.with_timeout_opt(ms, f)
}

///|
/// Run `f` with a deadline of `ms` milliseconds. On timeout `f` is cancelled
/// (which cancels the GIO operation it awaits) and a `GError` with
/// `is_timeout()` (`G_IO_ERROR_TIMED_OUT`) is raised; other errors propagate.
pub async fn[X] with_timeout(ms : Int32, f : async () -> X) -> X {
  @async.with_timeout(
    ms,
    f,
    error=GError::new(
      "g-io-error-quark",
      24,
      "operation timed out after \{ms} ms",
    ),
  )
}

///|
/// Run all async tasks concurrently (optionally bounded by `max_concurrent`)
/// and collect results in order.
pub async fn[X] all_async(
  tasks : ArrayView[async () -> X],
  max_concurrent? : Int32,
) -> Array[X] {
  match max_concurrent {
    None => @async.all(tasks)
    Some(limit) => {
      let eff = if limit < 1 { 1 } else { limit }
      let sem = @async.Semaphore(eff)
      let results : Array[X?] = Array::make(tasks.length(), None)
      @async.with_task_group(fn(tg) {
        for i in 0..<tasks.length() {
          let task = tasks[i]
          let _ = tg.spawn(async fn() {
            sem.acquire()
            defer sem.release()
            results[i] = Some(task())
          })
        }
      })
      let out : Array[X] = Array(capacity=tasks.length())
      for r in results {
        match r {
          Some(v) => out.push(v)
          None => abort("all_async: incomplete task result")
        }
      }
      out
    }
  }
}

///|
/// Run async tasks concurrently and return the first successful result.
pub async fn[X] any_async(
  tasks : ArrayView[async () -> X],
  max_concurrent? : Int32,
  allow_failure~ : Bool = false,
) -> X {
  match max_concurrent {
    None => @async.any(tasks, allow_failure~)
    Some(limit) => {
      let eff = if limit < 1 { 1 } else { limit }
      let sem = @async.Semaphore(eff)
      let wrapped : Array[async () -> X] = Array(capacity=tasks.length())
      for t in tasks {
        wrapped.push(async fn() {
          sem.acquire()
          defer sem.release()
          t()
        })
      }
      @async.any(wrapped, allow_failure~)
    }
  }
}

///|
/// Cooperative condition variable backed by `moonbitlang/core/async`.
pub struct AsyncCond {
  priv inner : @async.Cond
}

///|
pub fn AsyncCond::new() -> AsyncCond {
  { inner: @async.Cond(), }
}

///|
pub fn AsyncCond::signal(self : AsyncCond) -> Unit {
  self.inner.signal()
}

///|
pub fn AsyncCond::broadcast(self : AsyncCond) -> Unit {
  self.inner.broadcast()
}

///|
pub async fn AsyncCond::wait(self : AsyncCond) -> Unit noraise {
  self.inner.wait()
}

///|
/// Cooperative counting semaphore backed by `moonbitlang/core/async`.
pub struct AsyncSemaphore {
  priv inner : @async.Semaphore
}

///|
pub fn AsyncSemaphore::new(
  size : Int32,
  initial_value? : Int32,
) -> AsyncSemaphore {
  match initial_value {
    Some(v) => { inner: @async.Semaphore(size, initial_value=v), }
    None => { inner: @async.Semaphore(size), }
  }
}

///|
pub async fn AsyncSemaphore::acquire(self : AsyncSemaphore) -> Unit noraise {
  self.inner.acquire()
}

///|
pub fn AsyncSemaphore::release(self : AsyncSemaphore) -> Unit {
  self.inner.release()
}

///|
pub fn AsyncSemaphore::try_acquire(self : AsyncSemaphore) -> Bool {
  self.inner.try_acquire()
}

///|
/// Cooperative mutex backed by `moonbitlang/core/async`.
pub struct AsyncMutex {
  priv inner : @async.Mutex
}

///|
pub fn AsyncMutex::new() -> AsyncMutex {
  { inner: @async.Mutex(), }
}

///|
pub async fn AsyncMutex::acquire(self : AsyncMutex) -> Unit noraise {
  self.inner.acquire()
}

///|
pub fn AsyncMutex::release(self : AsyncMutex) -> Unit {
  self.inner.release()
}

///|
pub fn AsyncMutex::try_acquire(self : AsyncMutex) -> Bool {
  self.inner.try_acquire()
}

///|
/// Bounded or unbounded cooperative MPMC async queue backed by `moonbitlang/core/async`.
pub struct AsyncQueue[X] {
  priv inner : @async.Queue[X]
}

///|
pub fn[X] AsyncQueue::unbounded() -> AsyncQueue[X] {
  { inner: @async.Queue(kind=Unbounded), }
}

///|
pub fn[X] AsyncQueue::bounded(capacity : Int32) -> AsyncQueue[X] {
  { inner: @async.Queue(kind=Blocking(capacity)), }
}

///|
pub fn[X] AsyncQueue::discard_oldest(capacity : Int32) -> AsyncQueue[X] {
  { inner: @async.Queue(kind=DiscardOldest(capacity)), }
}

///|
pub fn[X] AsyncQueue::discard_latest(capacity : Int32) -> AsyncQueue[X] {
  { inner: @async.Queue(kind=DiscardLatest(capacity)), }
}

///|
pub async fn[X] AsyncQueue::put(self : AsyncQueue[X], item : X) -> Unit {
  self.inner.put(item)
}

///|
pub fn[X] AsyncQueue::try_put(self : AsyncQueue[X], item : X) -> Bool raise {
  self.inner.try_put(item)
}

///|
pub async fn[X] AsyncQueue::get(self : AsyncQueue[X]) -> X {
  self.inner.get()
}

///|
pub fn[X] AsyncQueue::try_get(self : AsyncQueue[X]) -> X? raise {
  self.inner.try_get()
}

///|
pub fn[X] AsyncQueue::close(
  self : AsyncQueue[X],
  clear~ : Bool = false,
) -> Unit {
  self.inner.close(clear~)
}

///|
/// Handle to a task spawned in an `AsyncScope`.
pub struct AsyncTask[X] {
  priv inner : @async.Task[X]
}

///|
pub async fn[X] AsyncTask::wait(self : AsyncTask[X]) -> X {
  self.inner.wait()
}

///|
pub fn[X] AsyncTask::try_wait(self : AsyncTask[X]) -> X? raise {
  self.inner.try_wait()
}

///|
pub fn[X] AsyncTask::cancel(self : AsyncTask[X]) -> Unit {
  self.inner.cancel()
}

///|
/// Structured-concurrency task scope wrapping `@async.TaskGroup`, usable from
/// GTK / Gio packages without importing experimental core packages directly.
pub struct AsyncScope {
  priv inner : @async.TaskGroup
}

///|
#callsite(autofill(loc))
pub fn[X] AsyncScope::spawn(
  self : AsyncScope,
  f : async () -> X,
  no_wait~ : Bool = false,
  allow_failure~ : Bool = false,
  loc~ : SourceLoc,
) -> AsyncTask[X] {
  { inner: self.inner.spawn(f, no_wait~, allow_failure~, loc~), }
}

///|
#callsite(autofill(loc))
pub fn AsyncScope::spawn_bg(
  self : AsyncScope,
  f : async () -> Unit,
  no_wait~ : Bool = true,
  allow_failure~ : Bool = false,
  loc~ : SourceLoc,
) -> Unit {
  self.inner.spawn_bg(f, no_wait~, allow_failure~, loc~)
}

///|
pub fn AsyncScope::add_defer(
  self : AsyncScope,
  f : async () -> Unit nocancel,
) -> Unit {
  self.inner.add_defer(f)
}

///|
pub async fn AsyncScope::return_immediately(self : AsyncScope) -> Unit noraise {
  self.inner.return_immediately()
}

///|
/// Execute `f` inside a structured `AsyncScope`, waiting for child tasks before returning.
pub async fn with_async_scope(f : async (AsyncScope) -> Unit) -> Unit {
  @async.with_task_group(async fn(tg) { f({ inner: tg, }) })
}

///|
/// Proof token witnessing execution on the GTK/main thread.
pub struct MainThreadMarker {
  priv _unit : Unit
}

///|
pub fn MainThreadMarker::obtain() -> MainThreadMarker? {
  if is_main_thread() {
    Some({ _unit: (), })
  } else {
    None
  }
}

///|
pub fn MainThreadMarker::assert_main() -> MainThreadMarker {
  match MainThreadMarker::obtain() {
    Some(m) => m
    None => abort("MainThreadMarker::assert_main called off the main thread")
  }
}

///|
pub fn[X] MainThreadMarker::run_on_main(
  f : (MainThreadMarker) -> X raise?,
) -> X raise? {
  f(MainThreadMarker::assert_main())
}

///|
pub async fn[X] MainThreadMarker::run_on_main_async(
  f : async (MainThreadMarker) -> X,
) -> X {
  pump_glib_events_ms(0)
  f(MainThreadMarker::assert_main())
}

///|
/// Thread-safe one-shot bridge for `GAsyncReadyCallback` (`*_async` / `*_finish`).
/// The C callback completes on any GLib/Gio worker thread without touching
/// MoonBit reference counts, waking the awaiting MoonBit coroutine over
/// `GLibMainLoopDriver` (`@async.Cond`, zero polling).
pub type GioAsyncBox

///|
extern "C" fn linux_gio_async_box_new_ffi() -> GioAsyncBox = "linux_gio_async_box_new"

///|
extern "C" fn linux_gio_async_box_callback_addr_ffi() -> UInt64 = "linux_gio_async_box_callback_addr"

///|
#borrow(box)
extern "C" fn linux_gio_async_box_userdata_retain_ffi(
  box : GioAsyncBox,
) -> UInt64 = "linux_gio_async_box_userdata_retain"

///|
#borrow(box)
extern "C" fn linux_gio_async_box_is_ready_ffi(box : GioAsyncBox) -> Int32 = "linux_gio_async_box_is_ready"

///|
#borrow(box)
extern "C" fn linux_gio_async_box_take_result_ffi(
  box : GioAsyncBox,
) -> NullableHandle = "linux_gio_async_box_take_result"

///|
#borrow(box)
extern "C" fn linux_keep_alive_async_box_ffi(box : GioAsyncBox) -> Unit = "linux_keep_alive"

///|
extern "C" fn linux_cancellable_new_ffi() -> NullableHandle = "linux_cancellable_new"

///|
#borrow(c)
extern "C" fn linux_cancellable_cancel_ffi(c : GObjectHandle) -> Unit = "linux_cancellable_cancel"

///|
let gio_waiters : Array[(GioAsyncBox, @async.Cond)] = []

///|
/// Thread-safe C MPSC stream bridging background C producers to main-thread
/// MoonBit `async` consumers with zero polling.
pub type NativeAsyncStream

///|
extern "C" fn linux_async_stream_new_ffi() -> NativeAsyncStream = "linux_async_stream_new"

///|
#borrow(s)
extern "C" fn linux_async_stream_push_i64_ffi(
  s : NativeAsyncStream,
  val : Int64,
) -> Int32 = "linux_async_stream_push_i64"

///|
#borrow(s, obj)
extern "C" fn linux_async_stream_push_gobject_ffi(
  s : NativeAsyncStream,
  obj : GObjectHandle,
) -> Int32 = "linux_async_stream_push_gobject"

///|
#borrow(s)
extern "C" fn linux_async_stream_close_ffi(s : NativeAsyncStream) -> Unit = "linux_async_stream_close"

///|
#borrow(s)
extern "C" fn linux_async_stream_has_pending_ffi(
  s : NativeAsyncStream,
) -> Int32 = "linux_async_stream_has_pending"

///|
#borrow(s, out_val)
extern "C" fn linux_async_stream_try_pop_i64_ffi(
  s : NativeAsyncStream,
  out_val : FixedArray[Int64],
) -> Int32 = "linux_async_stream_try_pop_i64"

///|
#borrow(s, out_state)
extern "C" fn linux_async_stream_try_pop_gobject_ffi(
  s : NativeAsyncStream,
  out_state : FixedArray[Int32],
) -> NullableHandle = "linux_async_stream_try_pop_gobject"

///|
#borrow(s)
extern "C" fn linux_keep_alive_stream_ffi(s : NativeAsyncStream) -> Unit = "linux_keep_alive"

///|
let stream_waiters : Array[(NativeAsyncStream, @async.Cond)] = []

///|
fn remove_gio_waiter(cond : @async.Cond) -> Unit {
  let mut i = 0
  while i < gio_waiters.length() {
    if physical_equal(gio_waiters[i].1, cond) {
      let last = gio_waiters.pop().unwrap()
      if i < gio_waiters.length() {
        gio_waiters[i] = last
      }
      return
    }
    i += 1
  }
}

///|
fn remove_stream_waiter(cond : @async.Cond) -> Unit {
  let mut i = 0
  while i < stream_waiters.length() {
    if physical_equal(stream_waiters[i].1, cond) {
      let last = stream_waiters.pop().unwrap()
      if i < stream_waiters.length() {
        stream_waiters[i] = last
      }
      return
    }
    i += 1
  }
}

///|
/// Broadcast notifications for any completed `GioAsyncBox` or newly populated
/// `NativeAsyncStream` since the last `GLibMainLoopDriver::poll` cycle.
fn drain_async_notifications() -> Unit {
  if gio_waiters.is_empty() && stream_waiters.is_empty() {
    ignore(linux_async_consume_notify_ffi())
    return
  }
  ignore(linux_async_consume_notify_ffi())
  let mut i = 0
  while i < gio_waiters.length() {
    let (b, cond) = gio_waiters[i]
    if b.is_ready() {
      let last = gio_waiters.pop().unwrap()
      if i < gio_waiters.length() {
        gio_waiters[i] = last
      }
      cond.broadcast()
    } else {
      i += 1
    }
  }
  let mut j = 0
  while j < stream_waiters.length() {
    let (s, cond) = stream_waiters[j]
    if linux_async_stream_has_pending_ffi(s) != 0 {
      let last = stream_waiters.pop().unwrap()
      if j < stream_waiters.length() {
        stream_waiters[j] = last
      }
      cond.broadcast()
    } else {
      j += 1
    }
  }
}

///|
pub fn GioAsyncBox::new() -> GioAsyncBox {
  linux_gio_async_box_new_ffi()
}

///|
pub fn GioAsyncBox::is_ready(self : GioAsyncBox) -> Bool {
  linux_gio_async_box_is_ready_ffi(self) != 0
}

///|
/// Raw C `GAsyncReadyCallback` function pointer.
pub fn GioAsyncBox::callback_addr(_self : GioAsyncBox) -> UInt64 {
  linux_gio_async_box_callback_addr_ffi()
}

///|
/// Retain and return raw `gpointer user_data` for one `*_async` submission.
pub fn GioAsyncBox::retain_userdata(self : GioAsyncBox) -> UInt64 {
  let u = linux_gio_async_box_userdata_retain_ffi(self)
  linux_keep_alive_async_box_ffi(self)
  u
}

///|
/// Create a new `GCancellable`.
pub fn new_cancellable() -> GObjectHandle {
  adopt_gobject(linux_cancellable_new_ffi()).unwrap()
}

///|
/// Trigger cancellation on a `GCancellable`.
pub fn[T : IsGObject] cancel_cancellable(cancellable : T) -> Unit {
  let h = cancellable.as_gobject()
  linux_cancellable_cancel_ffi(h)
  keep_alive_gobject(h)
}

///|
/// Subscribe to a void signal on `source` as an `AsyncQueue[Unit]`.
/// Automatically closes the queue when `source` is disposed.
pub fn[S : IsGObject] signal_stream(
  source : S,
  detailed_signal : String,
  capacity~ : Int32 = 64,
) -> (AsyncQueue[Unit], SignalHandlerId) {
  let q : AsyncQueue[Unit] = if capacity > 0 {
    AsyncQueue::discard_oldest(capacity)
  } else {
    AsyncQueue::unbounded()
  }
  let sid = connect_void(source, detailed_signal, fn() {
    ignore(q.try_put(()) catch { _ => false })
  })
  on_dispose_weak(source, fn() { q.close() })
  (q, sid)
}

///|
async fn GioAsyncBox::wait_ready(
  self : GioAsyncBox,
  cancellable? : GObjectHandle,
) -> Unit noraise {
  if self.is_ready() {
    return
  }
  defer (if !self.is_ready() {
    match cancellable {
      Some(c) => {
        linux_cancellable_cancel_ffi(c)
        keep_alive_gobject(c)
      }
      None => ()
    }
  })
  if linux_glib_driver_is_active_ffi() != 0 {
    let cond = @async.Cond()
    gio_waiters.push((self, cond))
    defer remove_gio_waiter(cond)
    while !self.is_ready() {
      cond.wait()
    }
  } else {
    while !self.is_ready() {
      pump_glib_events_ms(0)
      if !self.is_ready() {
        @async.sleep(1)
      }
    }
  }
}

///|
/// Suspend until the Gio async callback fires and return the `GAsyncResult` handle.
/// If this coroutine is cancelled while waiting and `cancellable` is supplied,
/// `g_cancellable_cancel` is automatically invoked.
pub async fn GioAsyncBox::wait(
  self : GioAsyncBox,
  cancellable? : GObjectHandle,
) -> GObjectHandle noraise {
  self.wait_ready(cancellable?)
  adopt_gobject(linux_gio_async_box_take_result_ffi(self)).unwrap()
}

///|
/// Create an open multi-producer, single/multi-consumer native async stream.
pub fn NativeAsyncStream::new() -> NativeAsyncStream {
  linux_async_stream_new_ffi()
}

///|
/// Push an `Int64` event onto the stream; returns `false` if already closed.
pub fn NativeAsyncStream::push_i64(
  self : NativeAsyncStream,
  val : Int64,
) -> Bool {
  let ok = linux_async_stream_push_i64_ffi(self, val) == 0
  linux_keep_alive_stream_ffi(self)
  ok
}

///|
/// Push a `GObject` onto the stream; returns `false` if already closed.
pub fn[T : IsGObject] NativeAsyncStream::push_gobject(
  self : NativeAsyncStream,
  obj : T,
) -> Bool {
  let h = obj.as_gobject()
  let ok = linux_async_stream_push_gobject_ffi(self, h) == 0
  keep_alive_gobject(h)
  linux_keep_alive_stream_ffi(self)
  ok
}

///|
/// Close the stream and wake any awaiting consumers.
pub fn NativeAsyncStream::close(self : NativeAsyncStream) -> Unit {
  linux_async_stream_close_ffi(self)
  linux_keep_alive_stream_ffi(self)
}

///|
async fn NativeAsyncStream::wait_pending(
  self : NativeAsyncStream,
) -> Unit noraise {
  if linux_async_stream_has_pending_ffi(self) != 0 {
    return
  }
  if linux_glib_driver_is_active_ffi() != 0 {
    let cond = @async.Cond()
    stream_waiters.push((self, cond))
    defer remove_stream_waiter(cond)
    while linux_async_stream_has_pending_ffi(self) == 0 {
      cond.wait()
    }
  } else {
    while linux_async_stream_has_pending_ffi(self) == 0 {
      pump_glib_events_ms(0)
      if linux_async_stream_has_pending_ffi(self) == 0 {
        @async.sleep(1)
      }
    }
  }
}

///|
/// Receive the next `Int64` item in FIFO order, or `None` once closed and drained.
pub async fn NativeAsyncStream::next_i64(
  self : NativeAsyncStream,
) -> Int64? noraise {
  let out : FixedArray[Int64] = [0L]
  while true {
    let st = linux_async_stream_try_pop_i64_ffi(self, out)
    linux_keep_alive_stream_ffi(self)
    if st > 0 {
      return Some(out[0])
    }
    if st < 0 {
      return None
    }
    self.wait_pending()
  }
  None
}

///|
/// Receive the next `GObjectHandle` item in FIFO order, or `None` once closed and drained.
pub async fn NativeAsyncStream::next_gobject(
  self : NativeAsyncStream,
) -> GObjectHandle? noraise {
  let out_state : FixedArray[Int32] = [0]
  while true {
    let raw = linux_async_stream_try_pop_gobject_ffi(self, out_state)
    linux_keep_alive_stream_ffi(self)
    if out_state[0] > 0 {
      match adopt_gobject(raw) {
        Some(obj) => return Some(obj)
        None => ()
      }
    } else if out_state[0] < 0 {
      return None
    }
    self.wait_pending()
  }
  None
}
