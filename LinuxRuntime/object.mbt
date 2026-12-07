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
extern "C" fn linux_wrap_boxed_gtype_addr_ffi(
  raw : UInt64,
  gtype : UInt64,
  transfer_full : Int32,
) -> NullableHandle = "linux_wrap_boxed_gtype_addr"

///|
extern "C" fn linux_take_utf8_addr_ffi(
  raw : UInt64,
  free_after : Int32,
) -> String = "linux_take_utf8_addr"

///|
extern "C" fn linux_take_strv_addr_ffi(
  raw : UInt64,
  transfer_mode : Int32,
) -> FixedArray[String] = "linux_take_strv_addr"

///|
#borrow(h)
extern "C" fn linux_gobject_ref_count_ffi(h : GObjectHandle) -> Int32 = "linux_gobject_ref_count"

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
extern "C" fn linux_live_gobjects_ffi() -> Int32 = "linux_live_gobjects"

///|
extern "C" fn linux_live_boxed_ffi() -> Int32 = "linux_live_boxed"

///|
extern "C" fn linux_live_closures_ffi() -> Int32 = "linux_live_closures"

///|
extern "C" fn linux_drain_deferred_releases_ffi() -> Unit = "linux_drain_deferred_releases"

///|
#borrow(h)
extern "C" fn linux_keep_alive_gobject_ffi(h : GObjectHandle) -> Unit = "linux_keep_alive"

///|
#borrow(h)
extern "C" fn linux_keep_alive_boxed_ffi(h : BoxedHandle) -> Unit = "linux_keep_alive"

///|
#borrow(s)
extern "C" fn linux_keep_alive_string_ffi(s : String) -> Unit = "linux_keep_alive_str"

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
/// Wrap a raw boxed pointer by `GType` (used by multi-out C stubs).
pub fn wrap_boxed_raw(
  raw : UInt64,
  gtype : GType,
  transfer_full~ : Bool = true,
) -> BoxedHandle? {
  adopt_boxed(
    linux_wrap_boxed_gtype_addr_ffi(
      raw,
      gtype.raw(),
      if transfer_full {
        1
      } else {
        0
      },
    ),
  )
}

///|
/// Wrap a raw `GVariant *` (non-GBoxed refcounted value).
extern "C" fn linux_wrap_variant_addr_ffi(
  raw : UInt64,
  transfer_full : Int32,
) -> NullableHandle = "linux_wrap_variant_addr"

///|
pub fn wrap_variant_raw(
  raw : UInt64,
  transfer_full~ : Bool = true,
) -> BoxedHandle? {
  adopt_boxed(
    linux_wrap_variant_addr_ffi(raw, if transfer_full { 1 } else { 0 }),
  )
}

///|
/// Decode a raw `char *` address into a MoonBit `String?` (optionally `g_free`ing it).
pub fn take_utf8_raw(raw : UInt64, free_after~ : Bool = true) -> String? {
  string_or_none(linux_take_utf8_addr_ffi(raw, if free_after { 1 } else { 0 }))
}

///|
/// Decode a raw `char **` address into `Array[String]?`.
pub fn take_strv_raw(
  raw : UInt64,
  transfer_mode~ : Int32 = 2,
) -> Array[String]? {
  strv_or_none(linux_take_strv_addr_ffi(raw, transfer_mode))
}

///|
/// Number of live `GObjectHandle` values (leak checks in tests).
pub fn live_gobjects() -> Int32 {
  linux_live_gobjects_ffi()
}

///|
/// Number of live `BoxedHandle` values.
pub fn live_boxed() -> Int32 {
  linux_live_boxed_ffi()
}

///|
/// Number of live signal / source closures held by C.
pub fn live_closures() -> Int32 {
  linux_live_closures_ffi()
}

///|
/// Drain any same-thread deferred native GObject/Boxed/Waker releases and
/// cross-thread deferred MoonBit decrefs queued by GC finalizers.
pub fn drain_deferred_releases() -> Unit {
  linux_drain_deferred_releases_ffi()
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
  fn as_gobject(Self) -> GObjectHandle
  fn type_name(Self) -> String = _
  fn is_a(Self, GType) -> Bool = _
  fn ref_count(Self) -> Int32 = _
  fn is_floating(Self) -> Bool = _
  fn addr(Self) -> UInt64 = _
}

///|
/// Runtime type name of the instance (`"GtkButton"`), not of the static type.
impl IsGObject with fn type_name(self) {
  linux_instance_type_name_ffi(self.as_gobject())
}

///|
/// `g_type_check_instance_is_a`.
impl IsGObject with fn is_a(self, ty) {
  linux_instance_is_a_ffi(self.as_gobject(), ty.raw())
}

///|
/// `GObject.ref_count` (diagnostics only).
impl IsGObject with fn ref_count(self) {
  linux_gobject_ref_count_ffi(self.as_gobject())
}

///|
impl IsGObject with fn is_floating(self) {
  linux_gobject_is_floating_ffi(self.as_gobject())
}

///|
/// Address of the `GObject *` (identity; never dereference it).
impl IsGObject with fn addr(self) {
  linux_gobject_addr_ffi(self.as_gobject())
}

///|
pub impl IsGObject for GObjectHandle with fn as_gobject(self) {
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
/// Run `f(self)` for side effects and return `self` for fluent chaining.
pub fn GObjectHandle::tap(
  self : GObjectHandle,
  f : (GObjectHandle) -> Unit raise?,
) -> GObjectHandle raise? {
  f(self)
  self
}

///|
pub impl Eq for GObjectHandle with fn equal(self, other) {
  linux_gobject_addr_ffi(self) == linux_gobject_addr_ffi(other)
}

///|
pub extend GObjectHandle with Eq::{equal, not_equal}

///|
pub impl Hash for GObjectHandle with fn hash_combine(self, hasher) {
  hasher.combine(linux_gobject_addr_ffi(self))
}

///|
pub extend GObjectHandle with Hash::{hash_combine, hash}

///|
/// `GtkButton@0x…`
pub impl Show for GObjectHandle with fn output(self, logger) {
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
pub impl @debug.Debug for GObjectHandle with fn to_repr(self) {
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
pub impl Eq for BoxedHandle with fn equal(self, other) {
  linux_boxed_addr_ffi(self) == linux_boxed_addr_ffi(other)
}

///|
pub extend BoxedHandle with Eq::{equal, not_equal}

///|
pub impl Hash for BoxedHandle with fn hash_combine(self, hasher) {
  hasher.combine(linux_boxed_addr_ffi(self))
}

///|
pub extend BoxedHandle with Hash::{hash_combine, hash}

///|
pub impl Show for BoxedHandle with fn output(self, logger) {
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
pub impl @debug.Debug for BoxedHandle with fn to_repr(self) {
  @debug.Repr::literal(self.to_string())
}

///|
pub extend BoxedHandle with @debug.Debug::{to_repr}

///|
#borrow(h)
extern "C" fn linux_application_run_ffi(h : GObjectHandle) -> Int32 = "linux_application_run"

///|
/// Run a `GApplication` / `GtkApplication` (`g_application_run(app, 0, NULL)`)
/// with the MoonBit lock released so signals and sources can run.
pub fn[T : IsGObject] application_run(app : T) -> Int32 {
  let h = app.as_gobject()
  let rc = linux_application_run_ffi(h)
  keep_alive_gobject(h)
  rc
}

///|
#borrow(h)
extern "C" fn linux_boxed_is_a_ffi(h : BoxedHandle, ty : UInt64) -> Bool = "linux_boxed_is_a"

///|
pub fn boxed_is_a(h : BoxedHandle, ty : GType) -> Bool {
  let ok = linux_boxed_is_a_ffi(h, ty.raw())
  keep_alive_boxed(h)
  ok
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
  fn from_gobject(GObjectHandle) -> Self
  fn static_gtype() -> GType
}

///|
/// Implemented by every generated `GBoxed` / fundamental record wrapper (`as_boxed`).
pub(open) trait IsBoxed {
  fn as_boxed(Self) -> BoxedHandle
}

///|
/// A generated `GBoxed` wrapper that has a runtime `GType` (`static_gtype`).
pub(open) trait BoxedClass: IsBoxed {
  fn from_boxed(BoxedHandle) -> Self
  fn static_gtype() -> GType
}

///|
pub impl IsBoxed for BoxedHandle with fn as_boxed(self) {
  self
}

///|
pub extend BoxedHandle with IsBoxed::{as_boxed}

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
extern "C" fn linux_exit_process_ffi(code : Int32) -> Unit = "linux_exit_process"

///|
extern "C" fn linux_gvalue_new_ffi(gtype : UInt64) -> NullableHandle = "linux_gvalue_new"

///|
#borrow(gval)
extern "C" fn linux_gvalue_get_boxed_ffi(gval : BoxedHandle) -> NullableHandle = "linux_gvalue_get_boxed"

///|
#borrow(gval)
extern "C" fn linux_gvalue_dup_boxed_ffi(gval : BoxedHandle) -> NullableHandle = "linux_gvalue_dup_boxed"

///|
#borrow(gval, box_)
extern "C" fn linux_gvalue_set_boxed_ffi(
  gval : BoxedHandle,
  box_ : BoxedHandle,
) -> Unit = "linux_gvalue_set_boxed"

///|
#borrow(closure)
extern "C" fn linux_closure_new_ffi(
  invoke : FuncRef[
    ((FixedArray[NullableHandle]) -> BoxedHandle, FixedArray[NullableHandle]) -> BoxedHandle,
  ],
  closure : (FixedArray[NullableHandle]) -> BoxedHandle,
  closure_gtype : UInt64,
) -> NullableHandle = "linux_closure_new"

///|
#borrow(obj, name, params, ret_val)
extern "C" fn linux_signal_emit_gvalues_ffi(
  obj : GObjectHandle,
  name : String,
  params : FixedArray[BoxedHandle],
  ret_val : BoxedHandle,
) -> Unit = "linux_signal_emit_gvalues"

///|
/// Terminate the process with `code` (C `exit`), e.g. to propagate a
/// `g_application_run` status from `run_app`.
pub fn exit_process(code : Int32) -> Unit {
  linux_exit_process_ffi(code)
}

///|
#borrow(gval)
extern "C" fn linux_gvalue_type_ffi(gval : BoxedHandle) -> UInt64 = "linux_gvalue_type"

///|
/// Runtime `GType` stored in a `GValue` (`G_VALUE_TYPE(gval)`).
pub fn gvalue_type(gval : BoxedHandle) -> GType {
  let raw = linux_gvalue_type_ffi(gval)
  keep_alive_boxed(gval)
  GType::from_raw(raw)
}

///|
/// Allocate a new boxed `GValue` initialized with `gtype`.
pub fn gvalue_new(gtype : GType) -> BoxedHandle {
  adopt_boxed(linux_gvalue_new_ffi(gtype.raw())).unwrap()
}

///|
pub fn gvalue_get_boxed(gval : BoxedHandle) -> BoxedHandle? {
  let r = adopt_boxed(linux_gvalue_get_boxed_ffi(gval))
  keep_alive_boxed(gval)
  r
}

///|
pub fn gvalue_dup_boxed(gval : BoxedHandle) -> BoxedHandle? {
  let r = adopt_boxed(linux_gvalue_dup_boxed_ffi(gval))
  keep_alive_boxed(gval)
  r
}

///|
pub fn gvalue_set_boxed(gval : BoxedHandle, value : BoxedHandle?) -> Unit {
  let b = boxed_or_none(value)
  linux_gvalue_set_boxed_ffi(gval, b)
  keep_alive_boxed(gval)
  keep_alive_boxed(b)
}

///|
pub fn closure_new(
  closure_gtype : GType,
  f : (Array[BoxedHandle]) -> BoxedHandle?,
) -> BoxedHandle {
  let raw_fn : (FixedArray[NullableHandle]) -> BoxedHandle = fn(arr) {
    let out : Array[BoxedHandle] = Array(capacity=arr.length())
    for item in arr {
      match adopt_boxed(item) {
        Some(b) => out.push(b)
        None => ()
      }
    }
    boxed_or_none(f(out))
  }
  adopt_boxed(
    linux_closure_new_ffi(fn(g, args) { g(args) }, raw_fn, closure_gtype.raw()),
  ).unwrap()
}

///|
pub fn[T : IsGObject] signal_emit_gvalues(
  obj : T,
  signal_name : String,
  params : ArrayView[BoxedHandle],
  ret_gvalue? : BoxedHandle,
) -> Unit {
  let h = obj.as_gobject()
  let arr : FixedArray[BoxedHandle] = FixedArray::makei(params.length(), fn(i) {
    params[i]
  })
  let rv = boxed_or_none(ret_gvalue)
  linux_signal_emit_gvalues_ffi(h, signal_name, arr, rv)
  keep_alive_gobject(h)
  keep_alive_string(signal_name)
  for p in params {
    keep_alive_boxed(p)
  }
  keep_alive_boxed(rv)
}
