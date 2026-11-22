///|
#borrow(closure)
extern "C" fn linux_idle_add_ffi(
  invoke : FuncRef[(() -> Bool) -> Int],
  closure : () -> Bool,
  high_priority : Bool,
) -> UInt = "linux_idle_add"

///|
#borrow(closure)
extern "C" fn linux_timeout_add_ffi(
  interval_ms : UInt,
  invoke : FuncRef[(() -> Bool) -> Int],
  closure : () -> Bool,
) -> UInt = "linux_timeout_add"

///|
extern "C" fn linux_source_remove_ffi(id : UInt) -> Bool = "linux_source_remove"

///|
extern "C" fn linux_main_run_for_ffi(ms : UInt) -> Unit = "linux_main_run_for"

///|
extern "C" fn linux_main_iterate_pending_ffi() -> Int = "linux_main_iterate_pending"

///|
/// Run `f` from the default main context when it is idle (`g_idle_add`).
/// Return `true` to be called again, `false` to remove the source. The
/// returned id is for `source_remove`.
pub fn idle_add(f : () -> Bool, high_priority? : Bool = false) -> UInt {
  linux_idle_add_ffi(
    fn(g) {
      if g() {
        1
      } else {
        0
      }
    },
    f,
    high_priority,
  )
}

///|
/// Run `f` every `interval_ms` milliseconds (`g_timeout_add`). Return `true`
/// to keep the timer.
pub fn timeout_add(interval_ms : UInt, f : () -> Bool) -> UInt {
  linux_timeout_add_ffi(
    interval_ms,
    fn(g) {
      if g() {
        1
      } else {
        0
      }
    },
    f,
  )
}

///|
/// Run `f` once after `delay_ms` milliseconds.
pub fn timeout_add_once(delay_ms : UInt, f : () -> Unit) -> UInt {
  timeout_add(delay_ms, fn() {
    f()
    false
  })
}

///|
/// Remove a source by id (`g_source_remove`). Only call it for a source that
/// has not already removed itself.
pub fn source_remove(id : UInt) -> Bool {
  linux_source_remove_ffi(id)
}

///|
/// Run the default main context for `ms` milliseconds, then return. Handy in
/// tests and short scripts; applications use `Gio.Application::run`.
pub fn main_run_for(ms : UInt) -> Unit {
  linux_main_run_for_ffi(ms)
}

///|
/// Dispatch every event that is already pending, without blocking. Returns
/// how many iterations ran.
pub fn main_iterate_pending() -> Int {
  linux_main_iterate_pending_ffi()
}

///|
priv struct WakerBox {
  mut handler : () -> Unit
}

///|
/// Lock-free cross-thread main-loop wakeup handle.
/// `wake()` may be called from any foreign thread without acquiring the
/// MoonBit GIL or allocating on the MoonBit heap, coalescing bursts into a
/// single idle callback on GLib's default `GMainContext`.
pub type MainLoopWaker

///|
#borrow(box)
extern "C" fn linux_waker_new_ffi(
  invoke : FuncRef[(WakerBox) -> Unit],
  box : WakerBox,
) -> MainLoopWaker = "linux_waker_new"

///|
#borrow(w)
extern "C" fn linux_waker_wake_ffi(w : MainLoopWaker) -> Unit = "linux_waker_wake"

///|
#borrow(w)
extern "C" fn linux_waker_is_active_ffi(w : MainLoopWaker) -> Bool = "linux_waker_is_active"

///|
#borrow(w)
extern "C" fn linux_waker_close_ffi(w : MainLoopWaker) -> Unit = "linux_waker_close"

///|
#borrow(w)
extern "C" fn linux_keep_alive_waker_ffi(w : MainLoopWaker) -> Unit = "linux_keep_alive"

///|
/// Create a `MainLoopWaker` that invokes `on_wake` on the GLib main loop.
pub fn MainLoopWaker::new(on_wake : () -> Unit) -> MainLoopWaker {
  let box : WakerBox = { handler: on_wake }
  linux_waker_new_ffi(fn(b) { (b.handler)() }, box)
}

///|
/// Schedule `on_wake` on the GLib default main loop. Lock-free and safe from
/// foreign threads (coalesces concurrent/repeated wakes while pending).
pub fn MainLoopWaker::wake(self : MainLoopWaker) -> Unit {
  linux_waker_wake_ffi(self)
  linux_keep_alive_waker_ffi(self)
}

///|
/// `true` until `close()` is called.
pub fn MainLoopWaker::is_active(self : MainLoopWaker) -> Bool {
  let active = linux_waker_is_active_ffi(self)
  linux_keep_alive_waker_ffi(self)
  active
}

///|
/// Deactivate the waker, release the callback closure, and suppress any
/// pending or future wakeups. Safe to call multiple times.
pub fn MainLoopWaker::close(self : MainLoopWaker) -> Unit {
  linux_waker_close_ffi(self)
  linux_keep_alive_waker_ffi(self)
}

///|
/// Wrap this waker as a `Subscription` whose `cancel()` calls `close()`.
pub fn MainLoopWaker::to_subscription(self : MainLoopWaker) -> Subscription {
  Subscription::new(fn() { self.close() }, is_active=fn() { self.is_active() })
}
