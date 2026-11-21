///|
/// GObject subclassing support (`g_type_register_static_simple`) with typed
/// properties, signals, and automatic MoonBit closure cleanup.

///|
pub(all) enum SubclassPropValue {
  PString(String?)
  PInt(Int)
  PBool(Bool)
  PDouble(Double)
}

///|
#borrow(name)
extern "C" fn linux_subclass_builder_new_ffi(
  name : String,
  parent : UInt64,
) -> UInt64 = "linux_subclass_builder_new"

///|
#borrow(name, def_val)
extern "C" fn linux_subclass_add_prop_string_ffi(
  def_ptr : UInt64,
  name : String,
  def_val : String,
) -> Unit = "linux_subclass_add_prop_string"

///|
#borrow(name)
extern "C" fn linux_subclass_add_prop_int_ffi(
  def_ptr : UInt64,
  name : String,
  min_v : Int,
  max_v : Int,
  def_v : Int,
) -> Unit = "linux_subclass_add_prop_int"

///|
#borrow(name)
extern "C" fn linux_subclass_add_prop_bool_ffi(
  def_ptr : UInt64,
  name : String,
  def_v : Int,
) -> Unit = "linux_subclass_add_prop_bool"

///|
#borrow(name)
extern "C" fn linux_subclass_add_prop_double_ffi(
  def_ptr : UInt64,
  name : String,
  min_v : Double,
  max_v : Double,
  def_v : Double,
) -> Unit = "linux_subclass_add_prop_double"

///|
#borrow(name)
extern "C" fn linux_subclass_add_signal_void_ffi(
  def_ptr : UInt64,
  name : String,
) -> Unit = "linux_subclass_add_signal_void"

///|
#borrow(get_closure, set_closure)
extern "C" fn linux_subclass_set_handlers_ffi(
  def_ptr : UInt64,
  get_invoke : FuncRef[
    (
      (GObjectHandle, String, Int, UInt64) -> Unit,
      NullableHandle,
      String,
      Int,
      UInt64,
    ) -> Unit,
  ],
  get_closure : (GObjectHandle, String, Int, UInt64) -> Unit,
  set_invoke : FuncRef[
    (
      (GObjectHandle, String, Int, Int64, Double, String) -> Unit,
      NullableHandle,
      String,
      Int,
      Int64,
      Double,
      String,
    ) -> Unit,
  ],
  set_closure : (GObjectHandle, String, Int, Int64, Double, String) -> Unit,
) -> Unit = "linux_subclass_set_handlers"

///|
extern "C" fn linux_subclass_register_ffi(def_ptr : UInt64) -> UInt64 = "linux_subclass_register"

///|
#borrow(s)
extern "C" fn linux_subclass_out_string_ffi(ctx : UInt64, s : String) -> Unit = "linux_subclass_out_string"

///|
extern "C" fn linux_subclass_out_int_ffi(ctx : UInt64, v : Int) -> Unit = "linux_subclass_out_int"

///|
extern "C" fn linux_subclass_out_bool_ffi(ctx : UInt64, v : Int) -> Unit = "linux_subclass_out_bool"

///|
extern "C" fn linux_subclass_out_double_ffi(ctx : UInt64, v : Double) -> Unit = "linux_subclass_out_double"

///|
/// Builder for registering a custom `GType` inheriting from an existing `GObject` class.
pub struct SubclassBuilder {
  priv def_ptr : UInt64
  priv mut get_fn : ((GObjectHandle, String) -> SubclassPropValue?)?
  priv mut set_fn : ((GObjectHandle, String, SubclassPropValue) -> Unit)?
}

///|
pub fn SubclassBuilder::new(name : String, parent : GType) -> SubclassBuilder {
  let ptr = linux_subclass_builder_new_ffi(name, parent.raw())
  keep_alive_string(name)
  { def_ptr: ptr, get_fn: None, set_fn: None }
}

///|
pub fn SubclassBuilder::add_string_property(
  self : SubclassBuilder,
  name : String,
  default? : String = "",
) -> SubclassBuilder {
  linux_subclass_add_prop_string_ffi(self.def_ptr, name, default)
  keep_alive_string(name)
  keep_alive_string(default)
  self
}

///|
pub fn SubclassBuilder::add_int_property(
  self : SubclassBuilder,
  name : String,
  min : Int,
  max : Int,
  default? : Int = 0,
) -> SubclassBuilder {
  linux_subclass_add_prop_int_ffi(self.def_ptr, name, min, max, default)
  keep_alive_string(name)
  self
}

///|
pub fn SubclassBuilder::add_bool_property(
  self : SubclassBuilder,
  name : String,
  default? : Bool = false,
) -> SubclassBuilder {
  linux_subclass_add_prop_bool_ffi(self.def_ptr, name, if default { 1 } else { 0 })
  keep_alive_string(name)
  self
}

///|
pub fn SubclassBuilder::add_double_property(
  self : SubclassBuilder,
  name : String,
  min : Double,
  max : Double,
  default? : Double = 0.0,
) -> SubclassBuilder {
  linux_subclass_add_prop_double_ffi(self.def_ptr, name, min, max, default)
  keep_alive_string(name)
  self
}

///|
pub fn SubclassBuilder::add_void_signal(
  self : SubclassBuilder,
  name : String,
) -> SubclassBuilder {
  linux_subclass_add_signal_void_ffi(self.def_ptr, name)
  keep_alive_string(name)
  self
}

///|
pub fn SubclassBuilder::on_get_property(
  self : SubclassBuilder,
  f : (GObjectHandle, String) -> SubclassPropValue?,
) -> SubclassBuilder {
  self.get_fn = Some(f)
  self
}

///|
pub fn SubclassBuilder::on_set_property(
  self : SubclassBuilder,
  f : (GObjectHandle, String, SubclassPropValue) -> Unit,
) -> SubclassBuilder {
  self.set_fn = Some(f)
  self
}

///|
/// Register the subclass with GLib's type system and return its `GType`.
pub fn SubclassBuilder::register(self : SubclassBuilder) -> GType {
  let gf = self.get_fn
  let sf = self.set_fn
  let raw_get : (GObjectHandle, String, Int, UInt64) -> Unit = fn(
    obj,
    name,
    _kind,
    ctx,
  ) {
    match gf {
      Some(handler) =>
        match handler(obj, name) {
          Some(PString(s)) => {
            let arg = string_or_null(s)
            linux_subclass_out_string_ffi(ctx, arg)
            keep_alive_string(arg)
          }
          Some(PInt(v)) => linux_subclass_out_int_ffi(ctx, v)
          Some(PBool(b)) =>
            linux_subclass_out_bool_ffi(ctx, if b { 1 } else { 0 })
          Some(PDouble(d)) => linux_subclass_out_double_ffi(ctx, d)
          None => ()
        }
      None => ()
    }
  }
  let raw_set : (GObjectHandle, String, Int, Int64, Double, String) -> Unit = fn(
    obj,
    name,
    kind,
    ival,
    dval,
    sval,
  ) {
    match sf {
      Some(handler) => {
        let pv = if kind == 1 {
          PString(string_or_none(sval))
        } else if kind == 2 {
          PInt(ival.to_int())
        } else if kind == 3 {
          PBool(ival != 0L)
        } else {
          PDouble(dval)
        }
        handler(obj, name, pv)
      }
      None => ()
    }
  }
  linux_subclass_set_handlers_ffi(
    self.def_ptr,
    fn(g, o, n, k, ctx) { g(adopt_gobject(o).unwrap(), n, k, ctx) },
    raw_get,
    fn(g, o, n, k, iv, dv, sv) { g(adopt_gobject(o).unwrap(), n, k, iv, dv, sv) },
    raw_set,
  )
  GType::from_raw(linux_subclass_register_ffi(self.def_ptr))
}
