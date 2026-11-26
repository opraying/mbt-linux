///|
/// Closures are handed to C as `(FuncRef, closure)` pairs. A `FuncRef` cannot
/// capture, so the `invoke` function receives the closure as its first
/// argument; C keeps the closure alive (`moonbit_incref`) for as long as the
/// handler stays connected.

///|
#borrow(obj, name, closure)
extern "C" fn linux_connect_void_ffi(
  obj : GObjectHandle,
  name : String,
  invoke : FuncRef[(() -> Unit) -> Unit],
  closure : () -> Unit,
  after : Bool,
) -> UInt64 = "linux_connect_void"

///|
#borrow(obj, name, closure)
extern "C" fn linux_connect_void_obj_ffi(
  obj : GObjectHandle,
  name : String,
  invoke : FuncRef[((GObjectHandle?) -> Unit, NullableHandle) -> Unit],
  closure : (GObjectHandle?) -> Unit,
  after : Bool,
) -> UInt64 = "linux_connect_void_obj"

///|
#borrow(obj, name, closure)
extern "C" fn linux_connect_void_ptr_ffi(
  obj : GObjectHandle,
  name : String,
  invoke : FuncRef[((UInt64) -> Unit, UInt64) -> Unit],
  closure : (UInt64) -> Unit,
  after : Bool,
) -> UInt64 = "linux_connect_void_ptr"

///|
#borrow(obj, name, closure)
extern "C" fn linux_connect_void_u32_u32_u32_ffi(
  obj : GObjectHandle,
  name : String,
  invoke : FuncRef[
    ((UInt32, UInt32, UInt32) -> Unit, UInt32, UInt32, UInt32) -> Unit,
  ],
  closure : (UInt32, UInt32, UInt32) -> Unit,
  after : Bool,
) -> UInt64 = "linux_connect_void_u32_u32_u32"

///|
#borrow(obj, name, closure)
extern "C" fn linux_connect_bool_ffi(
  obj : GObjectHandle,
  name : String,
  invoke : FuncRef[(() -> Bool) -> Int32],
  closure : () -> Bool,
  after : Bool,
) -> UInt64 = "linux_connect_bool"

///|
#borrow(obj, id)
extern "C" fn linux_signal_disconnect_ffi(
  obj : GObjectHandle,
  id : UInt64,
) -> Unit = "linux_signal_disconnect"

///|
#borrow(obj, id)
extern "C" fn linux_signal_block_ffi(obj : GObjectHandle, id : UInt64) -> Unit = "linux_signal_block"

///|
#borrow(obj, id)
extern "C" fn linux_signal_unblock_ffi(
  obj : GObjectHandle,
  id : UInt64,
) -> Unit = "linux_signal_unblock"

///|
#borrow(obj, id)
extern "C" fn linux_signal_is_connected_ffi(
  obj : GObjectHandle,
  id : UInt64,
) -> Bool = "linux_signal_is_connected"

///|
#borrow(obj, name)
extern "C" fn linux_signal_emit_void_ffi(
  obj : GObjectHandle,
  name : String,
) -> Unit = "linux_signal_emit_void"

///|
#borrow(source, target)
extern "C" fn linux_signal_bind_lifetime_ffi(
  source : GObjectHandle,
  handler_id : UInt64,
  target : GObjectHandle,
) -> Unit = "linux_signal_bind_lifetime"

///|
#borrow(obj, closure)
extern "C" fn linux_object_weak_notify_ffi(
  obj : GObjectHandle,
  invoke : FuncRef[(() -> Unit) -> Unit],
  closure : () -> Unit,
) -> Unit = "linux_object_weak_notify"

///|
/// Identifies a connected signal handler (`gulong`). `0` means the connection
/// failed (unknown signal name).
pub struct SignalHandlerId(UInt64)

///|
pub fn SignalHandlerId::from_raw(id : UInt64) -> SignalHandlerId {
  SignalHandlerId(id)
}

///|
pub fn SignalHandlerId::raw(self : SignalHandlerId) -> UInt64 {
  self.0
}

///|
/// `true` when `connect_*` found the signal.
pub fn SignalHandlerId::is_valid(self : SignalHandlerId) -> Bool {
  self.0 != 0UL
}

///|
pub impl Eq for SignalHandlerId with fn equal(self, other) {
  self.0 == other.0
}

///|
pub extend SignalHandlerId with Eq::{equal, not_equal}

///|
pub impl Hash for SignalHandlerId with fn hash_combine(self, hasher) {
  hasher.combine(self.0)
}

///|
pub extend SignalHandlerId with Hash::{hash_combine, hash}

///|
pub impl Show for SignalHandlerId with fn output(self, logger) {
  logger.write_string("SignalHandlerId(\{self.0})")
}

///|
pub extend SignalHandlerId with Show::{output, to_string}

///|
pub impl @debug.Debug for SignalHandlerId with fn to_repr(self) {
  @debug.Repr::literal(self.to_string())
}

///|
pub extend SignalHandlerId with @debug.Debug::{to_repr}

///|
/// Connect `f` to a signal with no arguments and no return value
/// (`"clicked"`, `"activate"`). `detailed_signal` may carry a detail
/// (`"notify::label"`). The handler runs with the MoonBit lock held, on the
/// thread that emits the signal.
pub fn[T : IsGObject] connect_void(
  obj : T,
  detailed_signal : String,
  f : () -> Unit,
  after~ : Bool = false,
) -> SignalHandlerId {
  let h = obj.as_gobject()
  let id = linux_connect_void_ffi(h, detailed_signal, fn(g) { g() }, f, after)
  keep_alive_gobject(h)
  SignalHandlerId(id)
}

///|
/// Connect `f` to a signal whose single argument is a `GObject`
/// (`"closed"`, `"item-activated"` carry other shapes: see the generated
/// `connect_*` methods). `None` when the argument is NULL.
pub fn[T : IsGObject] connect_object(
  obj : T,
  detailed_signal : String,
  f : (GObjectHandle?) -> Unit,
  after~ : Bool = false,
) -> SignalHandlerId {
  let h = obj.as_gobject()
  let id = linux_connect_void_obj_ffi(
    h,
    detailed_signal,
    fn(g, x) { g(adopt_gobject(x)) },
    f,
    after,
  )
  keep_alive_gobject(h)
  SignalHandlerId(id)
}

///|
/// Connect `f` to a signal whose single argument is a raw pointer that is not
/// a `GObject` (a `GParamSpec *` for `"notify"`, a `GVariant *` for a
/// `GSimpleAction`'s `"activate"`). The address is only valid during the call.
pub fn[T : IsGObject] connect_pointer(
  obj : T,
  detailed_signal : String,
  f : (UInt64) -> Unit,
  after~ : Bool = false,
) -> SignalHandlerId {
  let h = obj.as_gobject()
  let id = linux_connect_void_ptr_ffi(
    h,
    detailed_signal,
    fn(g, p) { g(p) },
    f,
    after,
  )
  keep_alive_gobject(h)
  SignalHandlerId(id)
}

///|
/// Connect `f` to a signal with three `guint` arguments and no return value
/// (`GListModel::items-changed`: position, removed, added).
pub fn[T : IsGObject] connect_u32_u32_u32(
  obj : T,
  detailed_signal : String,
  f : (UInt32, UInt32, UInt32) -> Unit,
  after~ : Bool = false,
) -> SignalHandlerId {
  let h = obj.as_gobject()
  let id = linux_connect_void_u32_u32_u32_ffi(
    h,
    detailed_signal,
    fn(g, a, b, c) { g(a, b, c) },
    f,
    after,
  )
  keep_alive_gobject(h)
  SignalHandlerId(id)
}

///|
/// Connect `f` to a signal with no arguments that returns a `gboolean`
/// (`"close-request"`: return `true` to stop other handlers).
pub fn[T : IsGObject] connect_bool(
  obj : T,
  detailed_signal : String,
  f : () -> Bool,
  after~ : Bool = false,
) -> SignalHandlerId {
  let h = obj.as_gobject()
  let id = linux_connect_bool_ffi(
    h,
    detailed_signal,
    fn(g) { if g() { 1 } else { 0 } },
    f,
    after,
  )
  keep_alive_gobject(h)
  SignalHandlerId(id)
}

///|
/// Disconnect a handler. The closure is released.
pub fn[T : IsGObject] disconnect(obj : T, id : SignalHandlerId) -> Unit {
  let h = obj.as_gobject()
  linux_signal_disconnect_ffi(h, id.0)
  keep_alive_gobject(h)
}

///|
pub fn[T : IsGObject] block_handler(obj : T, id : SignalHandlerId) -> Unit {
  let h = obj.as_gobject()
  linux_signal_block_ffi(h, id.0)
  keep_alive_gobject(h)
}

///|
pub fn[T : IsGObject] unblock_handler(obj : T, id : SignalHandlerId) -> Unit {
  let h = obj.as_gobject()
  linux_signal_unblock_ffi(h, id.0)
  keep_alive_gobject(h)
}

///|
pub fn[T : IsGObject] is_connected(obj : T, id : SignalHandlerId) -> Bool {
  let h = obj.as_gobject()
  let r = linux_signal_is_connected_ffi(h, id.0)
  keep_alive_gobject(h)
  r
}

///|
/// Emit a signal that takes no arguments and returns nothing
/// (`g_signal_emit_by_name`).
pub fn[T : IsGObject] emit_void(obj : T, detailed_signal : String) -> Unit {
  let h = obj.as_gobject()
  linux_signal_emit_void_ffi(h, detailed_signal)
  keep_alive_gobject(h)
}

///|
/// Tie this handler's lifetime to `target`: when `target` is disposed, the
/// handler on `source` is automatically disconnected and its closure released.
/// Returns `self` for chaining.
pub fn[S : IsGObject, T : IsGObject] SignalHandlerId::bind_lifetime(
  self : SignalHandlerId,
  source : S,
  target : T,
) -> SignalHandlerId {
  if self.0 != 0UL {
    let src_h = source.as_gobject()
    let tgt_h = target.as_gobject()
    linux_signal_bind_lifetime_ffi(src_h, self.0, tgt_h)
    keep_alive_gobject(src_h)
    keep_alive_gobject(tgt_h)
  }
  self
}

///|
/// Connect `f` to a void signal on `source` without creating a strong reference
/// cycle to `target`. Holds a `WeakRef` to `target` and automatically
/// disconnects the handler when `target` is disposed.
pub fn[S : IsGObject, T : IsGObject + GObjectClass] connect_void_weak(
  source : S,
  detailed_signal : String,
  target : T,
  f : (T) -> Unit,
  after~ : Bool = false,
) -> SignalHandlerId {
  let weak = WeakRef::new(target)
  connect_void(
    source,
    detailed_signal,
    fn() {
      match weak.get() {
        Some(t) => f(t)
        None => ()
      }
    },
    after~,
  ).bind_lifetime(source, target)
}

///|
/// Register a weak-ref dispose callback (`g_object_weak_ref`) invoked when `obj`
/// is finalized/disposed. The closure is released after firing.
pub fn[T : IsGObject] on_dispose_weak(obj : T, f : () -> Unit) -> Unit {
  let h = obj.as_gobject()
  linux_object_weak_notify_ffi(h, fn(g) { g() }, f)
  keep_alive_gobject(h)
}

///|
/// Weakly connect `f` to `notify::prop_name` on `source`, bound to `target`'s
/// lifetime.
pub fn[S : IsGObject, T : IsGObject + GObjectClass] connect_notify_weak(
  source : S,
  prop_name : String,
  target : T,
  f : (T) -> Unit,
  after~ : Bool = false,
) -> SignalHandlerId {
  let weak = WeakRef::new(target)
  connect_pointer(
    source,
    "notify::\{prop_name}",
    fn(_pspec) {
      match weak.get() {
        Some(t) => f(t)
        None => ()
      }
    },
    after~,
  ).bind_lifetime(source, target)
}

///|
/// Weakly connect `f` to a single-`GObject` signal on `source`, bound to
/// `target`'s lifetime.
pub fn[S : IsGObject, T : IsGObject + GObjectClass] connect_object_weak(
  source : S,
  detailed_signal : String,
  target : T,
  f : (T, GObjectHandle?) -> Unit,
  after~ : Bool = false,
) -> SignalHandlerId {
  let weak = WeakRef::new(target)
  connect_object(
    source,
    detailed_signal,
    fn(arg) {
      match weak.get() {
        Some(t) => f(t, arg)
        None => ()
      }
    },
    after~,
  ).bind_lifetime(source, target)
}

///|
/// Run `f` and automatically disconnect `id` from `obj` when `f` returns or raises.
pub fn[T : IsGObject, R] with_signal(
  obj : T,
  id : SignalHandlerId,
  f : () -> R raise?,
) -> R raise? {
  defer disconnect(obj, id)
  f()
}

///|
/// Run `f` with signal handler `id` temporarily blocked on `obj`.
pub fn[T : IsGObject, R] with_signal_blocked(
  obj : T,
  id : SignalHandlerId,
  f : () -> R raise?,
) -> R raise? {
  block_handler(obj, id)
  defer unblock_handler(obj, id)
  f()
}
