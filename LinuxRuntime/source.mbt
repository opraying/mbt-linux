///|
#borrow(closure)
extern "C" fn linux_idle_add_ffi(
  invoke : FuncRef[(() -> Bool) -> Int32],
  closure : () -> Bool,
  high_priority : Bool,
) -> UInt32 = "linux_idle_add"

///|
#borrow(closure)
extern "C" fn linux_timeout_add_ffi(
  interval_ms : UInt32,
  invoke : FuncRef[(() -> Bool) -> Int32],
  closure : () -> Bool,
) -> UInt32 = "linux_timeout_add"

///|
extern "C" fn linux_source_remove_ffi(id : UInt32) -> Bool = "linux_source_remove"

///|
extern "C" fn linux_main_run_for_ffi(ms : UInt32) -> Unit = "linux_main_run_for"

///|
extern "C" fn linux_main_iterate_pending_ffi() -> Int32 = "linux_main_iterate_pending"

///|
/// Run `f` from the default main context when it is idle (`g_idle_add`).
/// Return `true` to be called again, `false` to remove the source. The
/// returned id is for `source_remove`. MainOnly: `f` always runs on the
/// thread iterating the default `GMainContext` (the home thread), so a
/// pending idle source registers no GIL source (`gil_source_count()`).
pub fn idle_add(f : () -> Bool, high_priority~ : Bool = false) -> UInt32 {
  linux_idle_add_ffi(fn(g) { if g() { 1 } else { 0 } }, f, high_priority)
}

///|
/// Run `f` every `interval_ms` milliseconds (`g_timeout_add`). Return `true`
/// to keep the timer. MainOnly like `idle_add` (no GIL source).
pub fn timeout_add(interval_ms : UInt32, f : () -> Bool) -> UInt32 {
  linux_timeout_add_ffi(interval_ms, fn(g) { if g() { 1 } else { 0 } }, f)
}

///|
/// Run `f` once after `delay_ms` milliseconds.
pub fn timeout_add_once(delay_ms : UInt32, f : () -> Unit) -> UInt32 {
  timeout_add(delay_ms, fn() {
    f()
    false
  })
}

///|
/// Remove a source by id (`g_source_remove`). Only call it for a source that
/// has not already removed itself.
pub fn source_remove(id : UInt32) -> Bool {
  linux_source_remove_ffi(id)
}

///|
/// Run the default main context for `ms` milliseconds, then return. Handy in
/// tests and short scripts; applications use `Gio.Application::run`.
pub fn main_run_for(ms : UInt32) -> Unit {
  linux_main_run_for_ffi(ms)
}

///|
/// Dispatch every event that is already pending, without blocking. Returns
/// how many iterations ran.
pub fn main_iterate_pending() -> Int32 {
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
#borrow(w)
extern "C" fn linux_waker_retain_raw_addr_ffi(w : MainLoopWaker) -> UInt64 = "linux_waker_retain_raw_addr"

///|
extern "C" fn linux_waker_wake_raw_addr_ffi(raw : UInt64) -> Unit = "linux_waker_wake_raw_addr"

///|
extern "C" fn linux_waker_release_raw_addr_ffi(raw : UInt64) -> Unit = "linux_waker_release_raw_addr"

///|
/// Create a `MainLoopWaker` that invokes `on_wake` on the GLib main loop.
pub fn MainLoopWaker::new(on_wake : () -> Unit) -> MainLoopWaker {
  let box : WakerBox = { handler: on_wake, }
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
/// Retain a raw refcounted C waker handle (`linux_waker_state_t *`) suitable
/// for foreign threads calling `MainLoopWaker::wake_raw` without touching
/// MoonBit GC or the GIL. Every non-zero handle must be paired with
/// `MainLoopWaker::release_raw`.
pub fn MainLoopWaker::retain_raw(self : MainLoopWaker) -> UInt64 {
  let raw = linux_waker_retain_raw_addr_ffi(self)
  linux_keep_alive_waker_ffi(self)
  raw
}

///|
/// Signal a retained raw waker handle (`retain_raw`) from any thread without
/// acquiring the MoonBit GIL or touching MoonBit GC handles.
pub fn MainLoopWaker::wake_raw(raw : UInt64) -> Unit {
  if raw != 0UL {
    linux_waker_wake_raw_addr_ffi(raw)
  }
}

///|
/// Release a retained raw waker handle obtained from `retain_raw`.
pub fn MainLoopWaker::release_raw(raw : UInt64) -> Unit {
  if raw != 0UL {
    linux_waker_release_raw_addr_ffi(raw)
  }
}

///|
extern "C" fn linux_waker_wake_raw_fn_addr_ffi() -> UInt64 = "linux_waker_wake_raw_fn_addr"

///|
/// Address of the pure-C `void linux_waker_wake_raw(void *raw_waker)`, matching
/// the `void (*)(void *)` ABI of raw C wakeup hooks such as hermes
/// `Runtime::set_wakeup_raw`. Pass a `retain_raw` handle as the user data;
/// waking never touches the MoonBit heap/RC or the GIL. Release the handle
/// with `MainLoopWaker::release_raw` after uninstalling the hook.
pub fn MainLoopWaker::wake_raw_fn_addr() -> UInt64 {
  linux_waker_wake_raw_fn_addr_ffi()
}

///|
extern "C" fn linux_gil_source_count_ffi() -> Int64 = "linux_gil_source_count"

///|
/// Live GIL sources (AnyThread callbacks: signal handlers, GClosures, weak
/// notifies, subclass vfuncs, generated GIO/GStreamer callbacks, spawned
/// threads). `0` means MoonBit runs on the lock-free single-threaded fast
/// path. MainOnly callbacks (`MainLoopWaker`, `idle_add`, `timeout_add`) do
/// not count.
pub fn gil_source_count() -> Int64 {
  linux_gil_source_count_ffi()
}

///|
extern "C" fn linux_affinity_violations_ffi() -> Int64 = "linux_affinity_violations"

///|
/// Number of MainOnly callbacks (`MainLoopWaker`, `idle_add`, `timeout_add`)
/// that fired off the home thread while no GIL source was live, i.e. the
/// default `GMainContext` was iterated on a foreign thread. Set
/// `LINUX_AFFINITY_ABORT=1` to abort on the first violation instead.
pub fn affinity_violation_count() -> Int64 {
  linux_affinity_violations_ffi()
}

///|
/// Wrap this waker as a `Subscription` whose `cancel()` calls `close()`.
pub fn MainLoopWaker::to_subscription(self : MainLoopWaker) -> Subscription {
  Subscription::new(fn() { self.close() }, is_active=fn() { self.is_active() })
}
