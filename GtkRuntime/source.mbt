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
