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

///|
/// Construct a `GObject` instance of `gtype` with construct-only and regular
/// properties (`g_object_new_with_properties`).
pub fn Object::new_with_props(
  gtype : @LinuxRuntime.GType,
  props : Array[(String, Value)],
) -> Object {
  let raw_props = props.map(fn(pair) { (pair.0, pair.1.as_boxed()) })
  Object::from_gobject(
    @LinuxRuntime.new_object_with_gvalues(gtype, raw_props).unwrap(),
  )
}

///|
/// Construct a `GObject` instance of `gtype` with `@LinuxRuntime.SubclassPropValue` pairs.
pub fn Object::new_with_prop_values(
  gtype : @LinuxRuntime.GType,
  props : Array[(String, @LinuxRuntime.SubclassPropValue)],
) -> Object {
  Object::from_gobject(
    @LinuxRuntime.new_object_with_properties(gtype, props).unwrap(),
  )
}

///|
/// Allocate and initialize a `GObject.Value` for `gtype`.
pub fn Value::new(gtype : @LinuxRuntime.GType) -> Value {
  Value::from_boxed(@LinuxRuntime.gvalue_new(gtype))
}

///|
pub fn Value::from_bool(v : Bool) -> Value {
  let val = Value::new(@LinuxRuntime.GType::boolean())
  val.set_boolean(v)
  val
}

///|
pub fn Value::from_int(v : Int) -> Value {
  let val = Value::new(@LinuxRuntime.GType::int())
  val.set_int(v)
  val
}

///|
pub fn Value::from_uint(v : UInt) -> Value {
  let val = Value::new(@LinuxRuntime.GType::uint())
  val.set_uint(v)
  val
}

///|
pub fn Value::from_int64(v : Int64) -> Value {
  let val = Value::new(@LinuxRuntime.GType::int64())
  val.set_int64(v)
  val
}

///|
pub fn Value::from_uint64(v : UInt64) -> Value {
  let val = Value::new(@LinuxRuntime.GType::uint64())
  val.set_uint64(v)
  val
}

///|
pub fn Value::from_float(v : Float) -> Value {
  let val = Value::new(@LinuxRuntime.GType::float())
  val.set_float(v)
  val
}

///|
pub fn Value::from_double(v : Double) -> Value {
  let val = Value::new(@LinuxRuntime.GType::double())
  val.set_double(v)
  val
}

///|
pub fn Value::from_string(v : String?) -> Value {
  let val = Value::new(@LinuxRuntime.GType::string())
  val.set_string(v)
  val
}

///|
pub fn Value::from_object(obj : &IsObject?) -> Value {
  let val = Value::new(@LinuxRuntime.GType::object())
  val.set_object(obj)
  val
}

///|
pub fn Value::from_boxed_handle(
  gtype : @LinuxRuntime.GType,
  h : @LinuxRuntime.BoxedHandle?,
) -> Value {
  let val = Value::new(gtype)
  val.set_boxed(h)
  val
}

///|
pub fn Value::from_enum(gtype : @LinuxRuntime.GType, raw : Int) -> Value {
  let val = Value::new(gtype)
  val.set_enum(raw)
  val
}

///|
pub fn Value::from_flags(gtype : @LinuxRuntime.GType, raw : UInt) -> Value {
  let val = Value::new(gtype)
  val.set_flags(raw)
  val
}

///|
pub fn Value::from_variant(v : @GLib.Variant?) -> Value {
  let val = Value::new(@LinuxRuntime.GType::variant())
  val.set_variant(v)
  val
}

///|
pub fn Value::get_boxed(self : Value) -> @LinuxRuntime.BoxedHandle? {
  @LinuxRuntime.gvalue_get_boxed(self.as_boxed())
}

///|
pub fn Value::dup_boxed(self : Value) -> @LinuxRuntime.BoxedHandle? {
  @LinuxRuntime.gvalue_dup_boxed(self.as_boxed())
}

///|
pub fn Value::set_boxed(self : Value, boxed : @LinuxRuntime.BoxedHandle?) -> Unit {
  @LinuxRuntime.gvalue_set_boxed(self.as_boxed(), boxed)
}

///|
pub fn Value::get_object(self : Value) -> Object? {
  self.object()
}

///|
pub fn Value::get_flags(self : Value) -> UInt {
  self.flags()
}

///|
pub fn Value::get_variant(self : Value) -> @GLib.Variant? {
  self.variant()
}

///|
/// Create a `GObject.Closure` backed by a MoonBit callback receiving `Array[Value]`.
pub fn Closure::new(f : (Array[Value]) -> Value?) -> Closure {
  let raw_cb = fn(raw_vals : Array[@LinuxRuntime.BoxedHandle]) {
    let vals = raw_vals.map(Value::from_boxed)
    match f(vals) {
      Some(v) => Some(v.as_boxed())
      None => None
    }
  }
  Closure::from_boxed(@LinuxRuntime.closure_new(Closure::static_gtype(), raw_cb))
}
