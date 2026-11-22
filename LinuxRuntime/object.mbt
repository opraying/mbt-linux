///|
/// GC-tracked reference to a `GObject`. The finalizer drops the reference.
/// Not `#external`: the value is a MoonBit external-object payload, and
/// `#external` would suppress the decref that runs the finalizer.
pub type GObjectHandle

///|
/// GC-tracked boxed value (`GBoxed` or a plain record with a free function).
/// The finalizer frees it.
pub type BoxedHandle

///|
/// FFI stand-in for a nullable handle. `Option` of a GC type has no C ABI, so
/// C returns NULL or a wrapped handle as this `#external` type and `adopt_*`
/// turns it into `GObjectHandle?` / `BoxedHandle?`.
#external
pub type NullableHandle

///|
#borrow(p)
extern "C" fn linux_is_null_ffi(p : NullableHandle) -> Bool = "linux_is_null"

///|
#borrow(p)
extern "C" fn linux_assume_gobject(p : NullableHandle) -> GObjectHandle = "linux_assume_handle"

///|
#borrow(p)
extern "C" fn linux_clone_gobject(p : NullableHandle) -> GObjectHandle = "linux_clone_handle"

///|
#borrow(p)
extern "C" fn linux_assume_boxed(p : NullableHandle) -> BoxedHandle = "linux_assume_handle"

///|
extern "C" fn linux_null_gobject_ffi() -> GObjectHandle = "linux_null_gobject"

///|
extern "C" fn linux_null_boxed_ffi() -> BoxedHandle = "linux_null_boxed"

///|
extern "C" fn linux_wrap_gobject_full_addr(raw : UInt64) -> NullableHandle = "linux_wrap_gobject_full"

///|
extern "C" fn linux_wrap_gobject_none_addr(raw : UInt64) -> NullableHandle = "linux_wrap_gobject_none"

///|
#borrow(h)
extern "C" fn linux_gobject_ref_count_ffi(h : GObjectHandle) -> Int = "linux_gobject_ref_count"

///|
#borrow(h)
extern "C" fn linux_gobject_is_floating_ffi(h : GObjectHandle) -> Bool = "linux_gobject_is_floating"

///|
#borrow(h)
extern "C" fn linux_gobject_addr_ffi(h : GObjectHandle) -> UInt64 = "linux_gobject_addr"

///|
#borrow(h)
extern "C" fn linux_boxed_addr_ffi(h : BoxedHandle) -> UInt64 = "linux_boxed_addr"

///|
extern "C" fn linux_live_gobjects_ffi() -> Int = "linux_live_gobjects"

///|
extern "C" fn linux_live_boxed_ffi() -> Int = "linux_live_boxed"

///|
extern "C" fn linux_live_closures_ffi() -> Int = "linux_live_closures"

///|
#borrow(h)
extern "C" fn linux_keep_alive_gobject_ffi(h : GObjectHandle) -> Unit = "linux_keep_alive"

///|
#borrow(h)
extern "C" fn linux_keep_alive_boxed_ffi(h : BoxedHandle) -> Unit = "linux_keep_alive"

///|
#borrow(s)
extern "C" fn linux_keep_alive_string_ffi(s : String) -> Unit = "linux_keep_alive"

///|
#borrow(h)
extern "C" fn linux_instance_type_name_ffi(h : GObjectHandle) -> String = "linux_instance_type_name"

///|
#borrow(h)
extern "C" fn linux_instance_is_a_ffi(h : GObjectHandle, ty : UInt64) -> Bool = "linux_instance_is_a"

///|
extern "C" fn linux_object_new_ffi(ty : UInt64) -> NullableHandle = "linux_object_new"

///|
/// NULL → `None`. A non-NULL value is a wrapped `GObjectHandle` (rc 1 from C).
pub fn adopt_gobject(p : NullableHandle) -> GObjectHandle? {
  if linux_is_null_ffi(p) {
    None
  } else {
    Some(linux_assume_gobject(p))
  }
}

///|
/// Like `adopt_gobject`, but increments the MoonBit RC instead of assuming sole ownership
/// (required when reading from a `REF_ARRAY` returned by `linux_glist_to_gobject_array`).
pub fn clone_gobject(p : NullableHandle) -> GObjectHandle? {
  if linux_is_null_ffi(p) {
    None
  } else {
    Some(linux_clone_gobject(p))
  }
}

///|
/// NULL → `None`. A non-NULL value is a wrapped `BoxedHandle` (rc 1 from C).
pub fn adopt_boxed(p : NullableHandle) -> BoxedHandle? {
  if linux_is_null_ffi(p) {
    None
  } else {
    Some(linux_assume_boxed(p))
  }
}

///|
/// `GObjectHandle?` → the handle a C stub expects: `None` becomes the
/// immortal handle whose inner pointer is NULL.
pub fn gobject_or_none(o : GObjectHandle?) -> GObjectHandle {
  match o {
    Some(x) => x
    None => linux_null_gobject_ffi()
  }
}

///|
/// `BoxedHandle?` → the handle a C stub expects (`None` is NULL).
pub fn boxed_or_none(o : BoxedHandle?) -> BoxedHandle {
  match o {
    Some(x) => x
    None => linux_null_boxed_ffi()
  }
}

///|
/// Wrap a raw `GObject *` (as an address) that the caller owns one reference
/// to. A floating reference is sunk. For hand-written bindings.
pub fn wrap_raw_full(raw : UInt64) -> GObjectHandle? {
  adopt_gobject(linux_wrap_gobject_full_addr(raw))
}

///|
/// Wrap a raw borrowed `GObject *` (as an address): takes its own reference
/// (`g_object_ref_sink`). For hand-written bindings.
pub fn wrap_raw_none(raw : UInt64) -> GObjectHandle? {
  adopt_gobject(linux_wrap_gobject_none_addr(raw))
}

///|
/// Number of live `GObjectHandle` values (leak checks in tests).
pub fn live_gobjects() -> Int {
  linux_live_gobjects_ffi()
}

///|
/// Number of live `BoxedHandle` values.
pub fn live_boxed() -> Int {
  linux_live_boxed_ffi()
}

///|
/// Number of live signal / source closures held by C.
pub fn live_closures() -> Int {
  linux_live_closures_ffi()
}

///|
/// Keep `h` alive until after the foreign call that used its raw pointer.
/// `ignore(h)` is dead-code-eliminated under `--release`; this is not.
pub fn keep_alive_gobject(h : GObjectHandle) -> Unit {
  linux_keep_alive_gobject_ffi(h)
}

///|
pub fn keep_alive_boxed(h : BoxedHandle) -> Unit {
  linux_keep_alive_boxed_ffi(h)
}

///|
pub fn keep_alive_string(s : String) -> Unit {
  linux_keep_alive_string_ffi(s)
}

///|
/// Implemented by every generated GObject class and interface wrapper. The
/// default methods work on any of them: `button.type_name()`.
pub(open) trait IsGObject {
  as_gobject(Self) -> GObjectHandle
  type_name(Self) -> String = _
  is_a(Self, GType) -> Bool = _
  ref_count(Self) -> Int = _
  is_floating(Self) -> Bool = _
  addr(Self) -> UInt64 = _
}

///|
/// Runtime type name of the instance (`"GtkButton"`), not of the static type.
impl IsGObject with type_name(self) {
  linux_instance_type_name_ffi(self.as_gobject())
}

///|
/// `g_type_check_instance_is_a`.
impl IsGObject with is_a(self, ty) {
  linux_instance_is_a_ffi(self.as_gobject(), ty.raw())
}

///|
/// `GObject.ref_count` (diagnostics only).
impl IsGObject with ref_count(self) {
  linux_gobject_ref_count_ffi(self.as_gobject())
}

///|
impl IsGObject with is_floating(self) {
  linux_gobject_is_floating_ffi(self.as_gobject())
}

///|
/// Address of the `GObject *` (identity; never dereference it).
impl IsGObject with addr(self) {
  linux_gobject_addr_ffi(self.as_gobject())
}

///|
pub impl IsGObject for GObjectHandle with as_gobject(self) {
  self
}

///|
pub extend GObjectHandle with IsGObject::{
  as_gobject,
  type_name,
  is_a,
  ref_count,
  is_floating,
  addr,
}

///|
pub impl Eq for GObjectHandle with equal(self, other) {
  linux_gobject_addr_ffi(self) == linux_gobject_addr_ffi(other)
}

///|
pub extend GObjectHandle with Eq::{equal, not_equal}

///|
pub impl Hash for GObjectHandle with hash_combine(self, hasher) {
  hasher.combine(linux_gobject_addr_ffi(self))
}

///|
pub extend GObjectHandle with Hash::{hash_combine, hash}

///|
/// `GtkButton@0x…`
pub impl Show for GObjectHandle with output(self, logger) {
  let a = linux_gobject_addr_ffi(self)
  if a == 0UL {
    logger.write_string("GObject(NULL)")
  } else {
    logger.write_string(
      "\{linux_instance_type_name_ffi(self)}@0x\{a.to_string(radix=16)}",
    )
  }
}

///|
pub extend GObjectHandle with Show::{output, to_string}

///|
pub impl @debug.Debug for GObjectHandle with to_repr(self) {
  @debug.Repr::literal(self.to_string())
}

///|
pub extend GObjectHandle with @debug.Debug::{to_repr}

///|
/// Address of the underlying boxed pointer (identity; never dereference it).
pub fn BoxedHandle::addr(self : BoxedHandle) -> UInt64 {
  linux_boxed_addr_ffi(self)
}

///|
pub impl Eq for BoxedHandle with equal(self, other) {
  linux_boxed_addr_ffi(self) == linux_boxed_addr_ffi(other)
}

///|
pub extend BoxedHandle with Eq::{equal, not_equal}

///|
pub impl Hash for BoxedHandle with hash_combine(self, hasher) {
  hasher.combine(linux_boxed_addr_ffi(self))
}

///|
pub extend BoxedHandle with Hash::{hash_combine, hash}

///|
pub impl Show for BoxedHandle with output(self, logger) {
  let a = linux_boxed_addr_ffi(self)
  if a == 0UL {
    logger.write_string("Boxed(NULL)")
  } else {
    logger.write_string("Boxed@0x\{a.to_string(radix=16)}")
  }
}

///|
pub extend BoxedHandle with Show::{output, to_string}

///|
pub impl @debug.Debug for BoxedHandle with to_repr(self) {
  @debug.Repr::literal(self.to_string())
}

///|
pub extend BoxedHandle with @debug.Debug::{to_repr}

///|
#borrow(h)
extern "C" fn linux_application_run_ffi(h : GObjectHandle) -> Int = "linux_application_run"

///|
/// Run a `GApplication` / `GtkApplication` (`g_application_run(app, 0, NULL)`)
/// with the MoonBit lock released so signals and sources can run.
pub fn[T : IsGObject] application_run(app : T) -> Int {
  let h = app.as_gobject()
  let rc = linux_application_run_ffi(h)
  keep_alive_gobject(h)
  rc
}

///|
/// Create a plain instance of `ty` (`g_object_new(ty, NULL)`). `None` when the
/// type is not instantiable.
pub fn new_object(ty : GType) -> GObjectHandle? {
  adopt_gobject(linux_object_new_ffi(ty.raw()))
}

///|
/// A generated class or interface wrapper that can be reached by a checked
/// downcast. `static_gtype` is the class's `get_type()`.
pub(open) trait GObjectClass: IsGObject {
  from_gobject(GObjectHandle) -> Self
  static_gtype() -> GType
}

///|
/// Checked downcast (`g_type_check_instance_is_a`): `Some` when the runtime
/// type of `obj` is `U` or a subtype of it. The result shares the same
/// underlying object.
pub fn[T : IsGObject, U : GObjectClass] cast(obj : T) -> U? {
  let h = obj.as_gobject()
  let ok = linux_instance_is_a_ffi(h, U::static_gtype().raw())
  keep_alive_gobject(h)
  if ok {
    Some(U::from_gobject(h))
  } else {
    None
  }
}

///|
extern "C" fn linux_exit_process_ffi(code : Int) -> Unit = "linux_exit_process"

///|
/// Terminate the process with `code` (C `exit`), e.g. to propagate a
/// `g_application_run` status from `run_app`.
pub fn exit_process(code : Int) -> Unit {
  linux_exit_process_ffi(code)
}
