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
#borrow(obj)
extern "C" fn linux_subclass_out_gobject_ffi(
  ctx : UInt64,
  obj : GObjectHandle,
) -> Unit = "linux_subclass_out_gobject"

///|
#borrow(closure)
extern "C" fn linux_subclass_set_init_ffi(
  def_ptr : UInt64,
  invoke : FuncRef[((UInt64) -> Unit, UInt64) -> Unit],
  closure : (UInt64) -> Unit,
) -> Unit = "linux_subclass_set_init"

///|
#borrow(closure)
extern "C" fn linux_subclass_set_dispose_ffi(
  def_ptr : UInt64,
  invoke : FuncRef[((UInt64) -> Unit, UInt64) -> Unit],
  closure : (UInt64) -> Unit,
) -> Unit = "linux_subclass_set_dispose"

///|
#borrow(closure)
extern "C" fn linux_subclass_set_finalize_ffi(
  def_ptr : UInt64,
  invoke : FuncRef[((UInt64) -> Unit, UInt64) -> Unit],
  closure : (UInt64) -> Unit,
) -> Unit = "linux_subclass_set_finalize"

///|
#borrow(get_n_closure, get_item_closure)
extern "C" fn linux_subclass_set_list_model_ffi(
  def_ptr : UInt64,
  item_type : UInt64,
  get_n_invoke : FuncRef[((GObjectHandle) -> UInt, NullableHandle) -> UInt],
  get_n_closure : (GObjectHandle) -> UInt,
  get_item_invoke : FuncRef[
    ((GObjectHandle, UInt, UInt64) -> Unit, NullableHandle, UInt, UInt64) -> Unit,
  ],
  get_item_closure : (GObjectHandle, UInt, UInt64) -> Unit,
) -> Unit = "linux_subclass_set_list_model"

///|
#borrow(model)
extern "C" fn linux_list_model_items_changed_ffi(
  model : GObjectHandle,
  pos : UInt,
  rm : UInt,
  add : UInt,
) -> Unit = "linux_list_model_items_changed"

///|
/// Builder for registering a custom `GType` inheriting from an existing `GObject` class.
pub struct SubclassBuilder {
  priv def_ptr : UInt64
  priv mut get_fn : ((GObjectHandle, String) -> SubclassPropValue?)?
  priv mut set_fn : ((GObjectHandle, String, SubclassPropValue) -> Unit)?
  priv mut init_fn : ((UInt64) -> Unit)?
  priv mut dispose_fn : ((UInt64) -> Unit)?
  priv mut finalize_fn : ((UInt64) -> Unit)?
  priv mut list_model : (
    GType,
    (GObjectHandle) -> UInt,
    (GObjectHandle, UInt) -> GObjectHandle?,
  )?
}

///|
pub fn SubclassBuilder::new(name : String, parent : GType) -> SubclassBuilder {
  let ptr = linux_subclass_builder_new_ffi(name, parent.raw())
  keep_alive_string(name)
  {
    def_ptr: ptr,
    get_fn: None,
    set_fn: None,
    init_fn: None,
    dispose_fn: None,
    finalize_fn: None,
    list_model: None,
  }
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
/// Run `f(instance)` from `instance_init`. The handle is taken with a plain
/// `g_object_ref` (a floating reference is never sunk); do not keep it past
/// the hook unless the object should be kept alive.
pub fn SubclassBuilder::on_init(
  self : SubclassBuilder,
  f : (GObjectHandle) -> Unit,
) -> SubclassBuilder {
  self.init_fn = Some(fn(addr) {
    match adopt_gobject(linux_wrap_gobject_nosink_addr_ffi(addr)) {
      Some(h) => f(h)
      None => ()
    }
  })
  self
}

///|
/// Run `f(instance)` from `dispose` (before chaining up).
pub fn SubclassBuilder::on_dispose(
  self : SubclassBuilder,
  f : (GObjectHandle) -> Unit,
) -> SubclassBuilder {
  self.dispose_fn = Some(fn(addr) {
    match adopt_gobject(linux_wrap_gobject_nosink_addr_ffi(addr)) {
      Some(h) => f(h)
      None => ()
    }
  })
  self
}

///|
/// Run `f(address)` from `finalize`. The instance is already past its last
/// reference, so the hook gets its address (a key for side tables), not a
/// handle: taking a reference during finalize is invalid in GObject.
pub fn SubclassBuilder::on_finalize(
  self : SubclassBuilder,
  f : (UInt64) -> Unit,
) -> SubclassBuilder {
  self.finalize_fn = Some(f)
  self
}

///|
extern "C" fn linux_wrap_gobject_nosink_addr_ffi(addr : UInt64) -> NullableHandle = "linux_wrap_gobject_nosink_addr"

///|
pub fn SubclassBuilder::implement_list_model(
  self : SubclassBuilder,
  item_type : GType,
  get_n_items : (GObjectHandle) -> UInt,
  get_item : (GObjectHandle, UInt) -> GObjectHandle?,
) -> SubclassBuilder {
  self.list_model = Some((item_type, get_n_items, get_item))
  self
}

///|
/// Emit `GListModel::items-changed` on `model`.
pub fn[T : IsGObject] list_model_items_changed(
  model : T,
  position : UInt,
  removed : UInt,
  added : UInt,
) -> Unit {
  let h = model.as_gobject()
  linux_list_model_items_changed_ffi(h, position, removed, added)
  keep_alive_gobject(h)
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
  match self.init_fn {
    Some(f) => linux_subclass_set_init_ffi(self.def_ptr, fn(g, p) { g(p) }, f)
    None => ()
  }
  match self.dispose_fn {
    Some(f) => linux_subclass_set_dispose_ffi(self.def_ptr, fn(g, p) { g(p) }, f)
    None => ()
  }
  match self.finalize_fn {
    Some(f) => linux_subclass_set_finalize_ffi(self.def_ptr, fn(g, p) { g(p) }, f)
    None => ()
  }
  match self.list_model {
    Some((item_type, get_n_items, get_item)) => {
      let raw_get_item : (GObjectHandle, UInt, UInt64) -> Unit = fn(
        obj,
        pos,
        ctx,
      ) {
        match get_item(obj, pos) {
          Some(item) => {
            linux_subclass_out_gobject_ffi(ctx, item)
            keep_alive_gobject(item)
          }
          None => ()
        }
      }
      linux_subclass_set_list_model_ffi(
        self.def_ptr,
        item_type.raw(),
        fn(g, o) { g(adopt_gobject(o).unwrap()) },
        get_n_items,
        fn(g, o, pos, ctx) { g(adopt_gobject(o).unwrap(), pos, ctx) },
        raw_get_item,
      )
    }
    None => ()
  }
  GType::from_raw(linux_subclass_register_ffi(self.def_ptr))
}