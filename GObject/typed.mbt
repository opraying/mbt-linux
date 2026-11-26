///|
/// - **Overlay**: higher-order
///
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
  props : ArrayView[(String, Value)],
) -> Object {
  let raw_props = Array::makei(props.length(), fn(i) {
    (props[i].0, props[i].1.as_boxed())
  })
  Object::from_gobject(
    @LinuxRuntime.new_object_with_gvalues(gtype, raw_props).unwrap(),
  )
}

///|
/// Construct a `GObject` instance of `gtype` with `@LinuxRuntime.SubclassPropValue` pairs.
pub fn Object::new_with_prop_values(
  gtype : @LinuxRuntime.GType,
  props : ArrayView[(String, @LinuxRuntime.SubclassPropValue)],
) -> Object {
  let arr = Array::makei(props.length(), fn(i) { props[i] })
  Object::from_gobject(
    @LinuxRuntime.new_object_with_properties(gtype, arr).unwrap(),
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
pub fn Value::from_int(v : Int32) -> Value {
  let val = Value::new(@LinuxRuntime.GType::int())
  val.set_int(v)
  val
}

///|
pub fn Value::from_uint(v : UInt32) -> Value {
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
/// Runtime `GType` held by this `Value` (`G_VALUE_TYPE`).
pub fn Value::value_type(self : Value) -> @LinuxRuntime.GType {
  @LinuxRuntime.gvalue_type(self.as_boxed())
}

///|
/// Wrap a typed `GBoxed` value into a new `GObject.Value`.
pub fn[T : @LinuxRuntime.BoxedClass] Value::of_boxed(boxed : T) -> Value {
  let val = Value::new(T::static_gtype())
  val.set_boxed(Some(boxed))
  val
}

///|
pub fn Value::from_enum(gtype : @LinuxRuntime.GType, raw : Int32) -> Value {
  let val = Value::new(gtype)
  val.set_enum(raw)
  val
}

///|
pub fn Value::from_flags(gtype : @LinuxRuntime.GType, raw : UInt32) -> Value {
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
/// Return the borrowed boxed value as `T` if this `Value` holds `T` (or a subtype).
pub fn[T : @LinuxRuntime.BoxedClass] Value::get_boxed(self : Value) -> T? {
  if !self.value_type().is_a(T::static_gtype()) {
    return None
  }
  @LinuxRuntime.gvalue_get_boxed(self.as_boxed()).map(T::from_boxed)
}

///|
/// Duplicate the boxed value as an owned `T` if this `Value` holds `T` (or a subtype).
pub fn[T : @LinuxRuntime.BoxedClass] Value::dup_boxed(self : Value) -> T? {
  if !self.value_type().is_a(T::static_gtype()) {
    return None
  }
  @LinuxRuntime.gvalue_dup_boxed(self.as_boxed()).map(T::from_boxed)
}

///|
/// Store a boxed wrapper (or `None` to clear) into this `Value`.
pub fn Value::set_boxed(self : Value, boxed : &@LinuxRuntime.IsBoxed?) -> Unit {
  @LinuxRuntime.gvalue_set_boxed(
    self.as_boxed(),
    boxed.map(fn(x) { x.as_boxed() }),
  )
}

///|
pub fn Value::get_object(self : Value) -> Object? {
  self.object()
}

///|
pub fn Value::get_flags(self : Value) -> UInt32 {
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
  Closure::from_boxed(
    @LinuxRuntime.closure_new(Closure::static_gtype(), raw_cb),
  )
}

///|
/// Bind `source_property` on `source` to `target_property` on `target` with
/// idiomatic boolean options (defaults to `sync_create=true`).
pub fn bind_property(
  source : &IsObject,
  source_property : String,
  target : &IsObject,
  target_property : String,
  bidirectional~ : Bool = false,
  sync_create~ : Bool = true,
  invert_boolean~ : Bool = false,
) -> Binding {
  let mut flags = BindingFlags::default()
  if bidirectional {
    flags = flags | BindingFlags::bidirectional()
  }
  if sync_create {
    flags = flags | BindingFlags::sync_create()
  }
  if invert_boolean {
    flags = flags | BindingFlags::invert_boolean()
  }
  source.bind_property(source_property, target, target_property, flags~)
}

///|
/// Wrap this `GObject.Binding` as an idempotent `@LinuxRuntime.Subscription`
/// whose `cancel()` calls `unbind()`. Holds `self` weakly so cycles never form.
pub fn Binding::to_subscription(self : Binding) -> @LinuxRuntime.Subscription {
  let weak = @LinuxRuntime.WeakRef::new(self)
  let unbound : Ref[Bool] = { val: false, }
  @LinuxRuntime.Subscription::new(
    fn() {
      if !unbound.val {
        unbound.val = true
        match weak.get() {
          Some(b) => b.unbind()
          None => ()
        }
      }
    },
    is_active=fn() { !unbound.val && weak.get() is Some(_) },
  )
}

///|
/// Bind `source_property` on `source` to `target_property` on `target` and
/// return an idempotent `@LinuxRuntime.Subscription` that calls `unbind()`.
pub fn bind_property_sub(
  source : &IsObject,
  source_property : String,
  target : &IsObject,
  target_property : String,
  bidirectional~ : Bool = false,
  sync_create~ : Bool = true,
  invert_boolean~ : Bool = false,
) -> @LinuxRuntime.Subscription {
  bind_property(
    source,
    source_property,
    target,
    target_property,
    bidirectional~,
    sync_create~,
    invert_boolean~,
  ).to_subscription()
}

///|
/// Subscribe to `notify` (or `notify::<property>`) on `obj`, returning a
/// cancellable `@LinuxRuntime.Subscription`.
pub fn on_notify(
  obj : &IsObject,
  property? : String,
  f : (Object, ParamSpec) -> Unit,
  after~ : Bool = false,
) -> @LinuxRuntime.Subscription {
  obj
  .as_gobject_object()
  .connect_notify(f, detail?=property, after~)
  .to_subscription(obj)
}
