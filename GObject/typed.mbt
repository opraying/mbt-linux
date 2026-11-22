///|
/// Hand-written idiomatic helpers for `GObject` (never overwritten by `LinuxTools`).

///|
/// Freeze `notify` emissions on `obj` for the duration of `f`, automatically
/// thawing via `defer` on both normal return and raised errors.
pub fn[T : IsObject, R] with_freeze_notify(
  obj : T,
  f : () -> R raise?,
) -> R raise? {
  obj.freeze_notify()
  defer obj.thaw_notify()
  f()
}

///|
/// Start registering a custom `GObject` subclass named `name`.
pub fn Object::subclass(name : String) -> @LinuxRuntime.SubclassBuilder {
  @LinuxRuntime.SubclassBuilder::new(name, Object::static_gtype())
}
