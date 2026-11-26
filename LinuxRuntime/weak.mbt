///|
/// GC-tracked `GWeakRef` slot. The finalizer clears it.
type WeakHandle

///|
#borrow(h)
extern "C" fn linux_weak_new_ffi(h : GObjectHandle) -> WeakHandle = "linux_weak_new"

///|
#borrow(w)
extern "C" fn linux_weak_get_ffi(w : WeakHandle) -> NullableHandle = "linux_weak_get"

///|
/// A typed weak reference to a `GObject` (`GWeakRef`): it does not keep the
/// object alive and reads as `None` once the object is gone.
pub struct WeakRef[T] {
  priv handle : WeakHandle
  priv wrap : (GObjectHandle) -> T
}

///|
pub fn[T : IsGObject + GObjectClass] WeakRef::new(obj : T) -> WeakRef[T] {
  {
    handle: linux_weak_new_ffi(IsGObject::as_gobject(obj)),
    wrap: GObjectClass::from_gobject,
  }
}

///|
/// A new strong reference typed as `T`, or `None` once the object has been
/// finalized.
pub fn[T] WeakRef::get(self : WeakRef[T]) -> T? {
  adopt_gobject(linux_weak_get_ffi(self.handle)).map(self.wrap)
}

///|
/// A bare `GObjectHandle` is the untyped `GObject` class, so it works with
/// every typed helper (`WeakRef[GObjectHandle]`, `cast`, …).
pub impl GObjectClass for GObjectHandle with fn from_gobject(h) {
  h
}

///|
pub impl GObjectClass for GObjectHandle with fn static_gtype() {
  GType::from_name("GObject").unwrap_or(GType::invalid())
}

///|
pub extend GObjectHandle with GObjectClass::{from_gobject, static_gtype}
