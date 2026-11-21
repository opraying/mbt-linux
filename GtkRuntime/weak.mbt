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
/// A weak reference to a `GObject` (`GWeakRef`): it does not keep the object
/// alive and reads as `None` once the object is gone.
pub struct WeakRef {
  priv handle : WeakHandle
}

///|
pub fn[T : IsGObject] WeakRef::new(obj : T) -> WeakRef {
  { handle: linux_weak_new_ffi(obj.as_gobject()) }
}

///|
/// A new strong reference, or `None` when the object has been finalized.
pub fn WeakRef::get(self : WeakRef) -> GObjectHandle? {
  adopt_gobject(linux_weak_get_ffi(self.handle))
}
