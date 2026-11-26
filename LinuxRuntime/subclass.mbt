///|
/// GObject subclassing support (`g_type_register_static_simple`) with typed
/// properties, signals, and automatic MoonBit closure cleanup.

///|
pub(all) enum SubclassPropValue {
  PString(String?)
  PInt(Int32)
  PBool(Bool)
  PDouble(Double)
  PInt64(Int64)
  PUInt(UInt32)
  PFloat(Float)
  PObject(GObjectHandle?)
  PBoxed(BoxedHandle?)
  PEnum(Int32)
  PFlags(UInt32)
  PVariant(BoxedHandle?)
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
  min_v : Int32,
  max_v : Int32,
  def_v : Int32,
) -> Unit = "linux_subclass_add_prop_int"

///|
#borrow(name)
extern "C" fn linux_subclass_add_prop_bool_ffi(
  def_ptr : UInt64,
  name : String,
  def_v : Int32,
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
extern "C" fn linux_subclass_add_prop_int64_ffi(
  def_ptr : UInt64,
  name : String,
  min_v : Int64,
  max_v : Int64,
  def_v : Int64,
) -> Unit = "linux_subclass_add_prop_int64"

///|
#borrow(name)
extern "C" fn linux_subclass_add_prop_uint_ffi(
  def_ptr : UInt64,
  name : String,
  min_v : UInt32,
  max_v : UInt32,
  def_v : UInt32,
) -> Unit = "linux_subclass_add_prop_uint"

///|
#borrow(name)
extern "C" fn linux_subclass_add_prop_float_ffi(
  def_ptr : UInt64,
  name : String,
  min_v : Float,
  max_v : Float,
  def_v : Float,
) -> Unit = "linux_subclass_add_prop_float"

///|
#borrow(name)
extern "C" fn linux_subclass_add_prop_object_ffi(
  def_ptr : UInt64,
  name : String,
  obj_gtype : UInt64,
) -> Unit = "linux_subclass_add_prop_object"

///|
#borrow(name)
extern "C" fn linux_subclass_add_prop_boxed_ffi(
  def_ptr : UInt64,
  name : String,
  boxed_gtype : UInt64,
) -> Unit = "linux_subclass_add_prop_boxed"

///|
#borrow(name)
extern "C" fn linux_subclass_add_prop_enum_ffi(
  def_ptr : UInt64,
  name : String,
  enum_gtype : UInt64,
  def_v : Int32,
) -> Unit = "linux_subclass_add_prop_enum"

///|
#borrow(name)
extern "C" fn linux_subclass_add_prop_flags_ffi(
  def_ptr : UInt64,
  name : String,
  flags_gtype : UInt64,
  def_v : UInt32,
) -> Unit = "linux_subclass_add_prop_flags"

///|
#borrow(name, vtype)
extern "C" fn linux_subclass_add_prop_variant_ffi(
  def_ptr : UInt64,
  name : String,
  vtype : String,
) -> Unit = "linux_subclass_add_prop_variant"

///|
#borrow(name, param_types)
extern "C" fn linux_subclass_add_signal_typed_ffi(
  def_ptr : UInt64,
  name : String,
  return_type : UInt64,
  param_types : FixedArray[UInt64],
  n_params : Int32,
) -> Unit = "linux_subclass_add_signal_typed"

///|
#borrow(name)
extern "C" fn linux_subclass_add_signal_void_ffi(
  def_ptr : UInt64,
  name : String,
) -> Unit = "linux_subclass_add_signal_void"

///|
#borrow(closure)
extern "C" fn linux_subclass_add_interface_ffi(
  def_ptr : UInt64,
  iface_type : UInt64,
  invoke : FuncRef[((UInt64) -> Unit, UInt64) -> Unit],
  closure : (UInt64) -> Unit,
) -> Unit = "linux_subclass_add_interface"

///|
#borrow(closure)
extern "C" fn linux_subclass_add_class_init_hook_ffi(
  def_ptr : UInt64,
  invoke : FuncRef[((UInt64, UInt64) -> Unit, UInt64, UInt64) -> Unit],
  closure : (UInt64, UInt64) -> Unit,
) -> Unit = "linux_subclass_add_class_init_hook"

///|
#borrow(get_closure, set_closure)
extern "C" fn linux_subclass_set_handlers_ffi(
  def_ptr : UInt64,
  get_invoke : FuncRef[
    (
      (GObjectHandle, String, Int32, UInt64) -> Unit,
      NullableHandle,
      String,
      Int32,
      UInt64,
    ) -> Unit,
  ],
  get_closure : (GObjectHandle, String, Int32, UInt64) -> Unit,
  set_invoke : FuncRef[
    (
      (
        GObjectHandle,
        String,
        Int32,
        Int64,
        Double,
        String,
        GObjectHandle?,
        BoxedHandle?,
      ) -> Unit,
      NullableHandle,
      String,
      Int32,
      Int64,
      Double,
      String,
      NullableHandle,
      NullableHandle,
    ) -> Unit,
  ],
  set_closure : (
    GObjectHandle,
    String,
    Int32,
    Int64,
    Double,
    String,
    GObjectHandle?,
    BoxedHandle?,
  ) -> Unit,
) -> Unit = "linux_subclass_set_handlers"

///|
extern "C" fn linux_subclass_register_ffi(def_ptr : UInt64) -> UInt64 = "linux_subclass_register"

///|
#borrow(s)
extern "C" fn linux_subclass_out_string_ffi(ctx : UInt64, s : String) -> Unit = "linux_subclass_out_string"

///|
extern "C" fn linux_subclass_out_int_ffi(ctx : UInt64, v : Int32) -> Unit = "linux_subclass_out_int"

///|
extern "C" fn linux_subclass_out_bool_ffi(ctx : UInt64, v : Int32) -> Unit = "linux_subclass_out_bool"

///|
extern "C" fn linux_subclass_out_double_ffi(ctx : UInt64, v : Double) -> Unit = "linux_subclass_out_double"

///|
#borrow(obj)
extern "C" fn linux_subclass_out_gobject_ffi(
  ctx : UInt64,
  obj : GObjectHandle,
) -> Unit = "linux_subclass_out_gobject"

///|
extern "C" fn linux_subclass_out_int64_ffi(ctx : UInt64, v : Int64) -> Unit = "linux_subclass_out_int64"

///|
extern "C" fn linux_subclass_out_uint_ffi(ctx : UInt64, v : UInt32) -> Unit = "linux_subclass_out_uint"

///|
extern "C" fn linux_subclass_out_float_ffi(ctx : UInt64, v : Float) -> Unit = "linux_subclass_out_float"

///|
#borrow(obj)
extern "C" fn linux_subclass_out_value_object_ffi(
  ctx : UInt64,
  obj : GObjectHandle,
) -> Unit = "linux_subclass_out_value_object"

///|
#borrow(box_)
extern "C" fn linux_subclass_out_value_boxed_ffi(
  ctx : UInt64,
  box_ : BoxedHandle,
) -> Unit = "linux_subclass_out_value_boxed"

///|
extern "C" fn linux_subclass_out_enum_ffi(ctx : UInt64, v : Int32) -> Unit = "linux_subclass_out_enum"

///|
extern "C" fn linux_subclass_out_flags_ffi(ctx : UInt64, v : UInt32) -> Unit = "linux_subclass_out_flags"

///|
#borrow(v)
extern "C" fn linux_subclass_out_variant_ffi(
  ctx : UInt64,
  v : BoxedHandle,
) -> Unit = "linux_subclass_out_variant"

///|
#borrow(obj, key, closure)
extern "C" fn linux_object_set_qdata_cleanup_ffi(
  obj : GObjectHandle,
  key : String,
  invoke : FuncRef[(() -> Unit) -> Unit],
  closure : () -> Unit,
) -> Unit = "linux_object_set_qdata_cleanup"

///|
#borrow(obj, key)
extern "C" fn linux_object_clear_qdata_ffi(
  obj : GObjectHandle,
  key : String,
) -> Unit = "linux_object_clear_qdata"

///|
#borrow(names, kinds, ivals, dvals, svals, objs, boxes)
extern "C" fn linux_object_new_with_properties_ffi(
  gtype : UInt64,
  names : FixedArray[String],
  kinds : FixedArray[Int32],
  ivals : FixedArray[Int64],
  dvals : FixedArray[Double],
  svals : FixedArray[String],
  objs : FixedArray[GObjectHandle],
  boxes : FixedArray[BoxedHandle],
) -> NullableHandle = "linux_object_new_with_properties"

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
  get_n_invoke : FuncRef[((GObjectHandle) -> UInt32, NullableHandle) -> UInt32],
  get_n_closure : (GObjectHandle) -> UInt32,
  get_item_invoke : FuncRef[
    ((GObjectHandle, UInt32, UInt64) -> Unit, NullableHandle, UInt32, UInt64) -> Unit,
  ],
  get_item_closure : (GObjectHandle, UInt32, UInt64) -> Unit,
) -> Unit = "linux_subclass_set_list_model"

///|
#borrow(model)
extern "C" fn linux_list_model_items_changed_ffi(
  model : GObjectHandle,
  pos : UInt32,
  rm : UInt32,
  add : UInt32,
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
    (GObjectHandle) -> UInt32,
    (GObjectHandle, UInt32) -> GObjectHandle?,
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
  default~ : String = "",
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
  min : Int32,
  max : Int32,
  default~ : Int32 = 0,
) -> SubclassBuilder {
  linux_subclass_add_prop_int_ffi(self.def_ptr, name, min, max, default)
  keep_alive_string(name)
  self
}

///|
pub fn SubclassBuilder::add_bool_property(
  self : SubclassBuilder,
  name : String,
  default~ : Bool = false,
) -> SubclassBuilder {
  linux_subclass_add_prop_bool_ffi(
    self.def_ptr,
    name,
    if default {
      1
    } else {
      0
    },
  )
  keep_alive_string(name)
  self
}

///|
pub fn SubclassBuilder::add_double_property(
  self : SubclassBuilder,
  name : String,
  min : Double,
  max : Double,
  default~ : Double = 0.0,
) -> SubclassBuilder {
  linux_subclass_add_prop_double_ffi(self.def_ptr, name, min, max, default)
  keep_alive_string(name)
  self
}

///|
pub fn SubclassBuilder::add_int64_property(
  self : SubclassBuilder,
  name : String,
  min : Int64,
  max : Int64,
  default~ : Int64 = 0L,
) -> SubclassBuilder {
  linux_subclass_add_prop_int64_ffi(self.def_ptr, name, min, max, default)
  keep_alive_string(name)
  self
}

///|
pub fn SubclassBuilder::add_uint_property(
  self : SubclassBuilder,
  name : String,
  min : UInt32,
  max : UInt32,
  default~ : UInt32 = 0U,
) -> SubclassBuilder {
  linux_subclass_add_prop_uint_ffi(self.def_ptr, name, min, max, default)
  keep_alive_string(name)
  self
}

///|
pub fn SubclassBuilder::add_float_property(
  self : SubclassBuilder,
  name : String,
  min : Float,
  max : Float,
  default~ : Float = 0.0F,
) -> SubclassBuilder {
  linux_subclass_add_prop_float_ffi(self.def_ptr, name, min, max, default)
  keep_alive_string(name)
  self
}

///|
pub fn SubclassBuilder::add_object_property(
  self : SubclassBuilder,
  name : String,
  obj_gtype : GType,
) -> SubclassBuilder {
  linux_subclass_add_prop_object_ffi(self.def_ptr, name, obj_gtype.raw())
  keep_alive_string(name)
  self
}

///|
pub fn SubclassBuilder::add_boxed_property(
  self : SubclassBuilder,
  name : String,
  boxed_gtype : GType,
) -> SubclassBuilder {
  linux_subclass_add_prop_boxed_ffi(self.def_ptr, name, boxed_gtype.raw())
  keep_alive_string(name)
  self
}

///|
pub fn SubclassBuilder::add_enum_property(
  self : SubclassBuilder,
  name : String,
  enum_gtype : GType,
  default~ : Int32 = 0,
) -> SubclassBuilder {
  linux_subclass_add_prop_enum_ffi(
    self.def_ptr,
    name,
    enum_gtype.raw(),
    default,
  )
  keep_alive_string(name)
  self
}

///|
pub fn SubclassBuilder::add_flags_property(
  self : SubclassBuilder,
  name : String,
  flags_gtype : GType,
  default~ : UInt32 = 0U,
) -> SubclassBuilder {
  linux_subclass_add_prop_flags_ffi(
    self.def_ptr,
    name,
    flags_gtype.raw(),
    default,
  )
  keep_alive_string(name)
  self
}

///|
pub fn SubclassBuilder::add_variant_property(
  self : SubclassBuilder,
  name : String,
  variant_type~ : String = "*",
) -> SubclassBuilder {
  linux_subclass_add_prop_variant_ffi(self.def_ptr, name, variant_type)
  keep_alive_string(name)
  keep_alive_string(variant_type)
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
/// Register a signal with optional typed parameter `GType`s and return `GType`
/// (`g_signal_newv`).
pub fn SubclassBuilder::add_signal(
  self : SubclassBuilder,
  name : String,
  param_types~ : Array[GType] = [],
  return_type~ : GType = GType::none(),
) -> SubclassBuilder {
  let raw_params : FixedArray[UInt64] = FixedArray::makei(
    param_types.length(),
    fn(i) { param_types[i].raw() },
  )
  linux_subclass_add_signal_typed_ffi(
    self.def_ptr,
    name,
    return_type.raw(),
    raw_params,
    param_types.length(),
  )
  keep_alive_string(name)
  self
}

///|
/// Attach an arbitrary GObject interface (`iface_gtype`) whose `interface_init`
/// receives the raw `GTypeInterface *` address.
pub fn SubclassBuilder::add_interface(
  self : SubclassBuilder,
  iface_gtype : GType,
  iface_init_cb : (UInt64) -> Unit,
) -> SubclassBuilder {
  linux_subclass_add_interface_ffi(
    self.def_ptr,
    iface_gtype.raw(),
    fn(g, iface_ptr) { g(iface_ptr) },
    iface_init_cb,
  )
  self
}

///|
/// Attach a `class_init` hook receiving `(g_class_addr, parent_class_addr)`.
pub fn SubclassBuilder::on_class_init(
  self : SubclassBuilder,
  f : (UInt64, UInt64) -> Unit,
) -> SubclassBuilder {
  linux_subclass_add_class_init_hook_ffi(
    self.def_ptr,
    fn(g, klass, parent_klass) { g(klass, parent_klass) },
    f,
  )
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
extern "C" fn linux_wrap_gobject_nosink_addr_ffi(
  addr : UInt64,
) -> NullableHandle = "linux_wrap_gobject_nosink_addr"

///|
pub fn SubclassBuilder::implement_list_model(
  self : SubclassBuilder,
  item_type : GType,
  get_n_items : (GObjectHandle) -> UInt32,
  get_item : (GObjectHandle, UInt32) -> GObjectHandle?,
) -> SubclassBuilder {
  self.list_model = Some((item_type, get_n_items, get_item))
  self
}

///|
/// Emit `GListModel::items-changed` on `model`.
pub fn[T : IsGObject] list_model_items_changed(
  model : T,
  position : UInt32,
  removed : UInt32,
  added : UInt32,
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
  let raw_get : (GObjectHandle, String, Int32, UInt64) -> Unit = fn(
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
          Some(PInt64(v)) => linux_subclass_out_int64_ffi(ctx, v)
          Some(PUInt(v)) => linux_subclass_out_uint_ffi(ctx, v)
          Some(PFloat(v)) => linux_subclass_out_float_ffi(ctx, v)
          Some(PObject(o)) => {
            let h = gobject_or_none(o)
            linux_subclass_out_value_object_ffi(ctx, h)
            keep_alive_gobject(h)
          }
          Some(PBoxed(b)) => {
            let h = boxed_or_none(b)
            linux_subclass_out_value_boxed_ffi(ctx, h)
            keep_alive_boxed(h)
          }
          Some(PEnum(v)) => linux_subclass_out_enum_ffi(ctx, v)
          Some(PFlags(v)) => linux_subclass_out_flags_ffi(ctx, v)
          Some(PVariant(v)) => {
            let h = boxed_or_none(v)
            linux_subclass_out_variant_ffi(ctx, h)
            keep_alive_boxed(h)
          }
          None => ()
        }
      None => ()
    }
  }
  let raw_set : (
    GObjectHandle,
    String,
    Int32,
    Int64,
    Double,
    String,
    GObjectHandle?,
    BoxedHandle?,
  ) -> Unit = fn(obj, name, kind, ival, dval, sval, oval, bval) {
    match sf {
      Some(handler) => {
        let pv = if kind == 1 {
          PString(string_or_none(sval))
        } else if kind == 2 {
          PInt(ival.to_int())
        } else if kind == 3 {
          PBool(ival != 0L)
        } else if kind == 4 {
          PDouble(dval)
        } else if kind == 5 {
          PInt64(ival)
        } else if kind == 6 {
          PUInt(ival.to_int().reinterpret_as_uint())
        } else if kind == 7 {
          PFloat(Float::from_double(dval))
        } else if kind == 8 {
          PObject(oval)
        } else if kind == 9 {
          PBoxed(bval)
        } else if kind == 10 {
          PEnum(ival.to_int())
        } else if kind == 11 {
          PFlags(ival.to_int().reinterpret_as_uint())
        } else {
          PVariant(bval)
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
    fn(g, o, n, k, iv, dv, sv, ov, bv) {
      g(
        adopt_gobject(o).unwrap(),
        n,
        k,
        iv,
        dv,
        sv,
        adopt_gobject(ov),
        adopt_boxed(bv),
      )
    },
    raw_set,
  )
  match self.init_fn {
    Some(f) => linux_subclass_set_init_ffi(self.def_ptr, fn(g, p) { g(p) }, f)
    None => ()
  }
  match self.dispose_fn {
    Some(f) =>
      linux_subclass_set_dispose_ffi(self.def_ptr, fn(g, p) { g(p) }, f)
    None => ()
  }
  match self.finalize_fn {
    Some(f) =>
      linux_subclass_set_finalize_ffi(self.def_ptr, fn(g, p) { g(p) }, f)
    None => ()
  }
  match self.list_model {
    Some((item_type, get_n_items, get_item)) => {
      let raw_get_item : (GObjectHandle, UInt32, UInt64) -> Unit = fn(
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

///|
/// Create a new instance of `ty` passing construct-only / initial properties
/// (`g_object_new_with_properties`).
pub fn new_object_with_properties(
  ty : GType,
  props : Array[(String, SubclassPropValue)],
) -> GObjectHandle? {
  if props.is_empty() {
    return new_object(ty)
  }
  let n = props.length()
  let names : FixedArray[String] = FixedArray::make(n, "")
  let kinds : FixedArray[Int32] = FixedArray::make(n, 0)
  let ivals : FixedArray[Int64] = FixedArray::make(n, 0L)
  let dvals : FixedArray[Double] = FixedArray::make(n, 0.0)
  let svals : FixedArray[String] = FixedArray::make(n, "")
  let null_obj = gobject_or_none(None)
  let null_box = boxed_or_none(None)
  let objs : FixedArray[GObjectHandle] = FixedArray::make(n, null_obj)
  let boxes : FixedArray[BoxedHandle] = FixedArray::make(n, null_box)
  for i in 0..<n {
    names[i] = props[i].0
    match props[i].1 {
      PString(s) => {
        kinds[i] = 1
        svals[i] = string_or_null(s)
      }
      PInt(v) => {
        kinds[i] = 2
        ivals[i] = v.to_int64()
      }
      PBool(b) => {
        kinds[i] = 3
        ivals[i] = if b { 1L } else { 0L }
      }
      PDouble(d) => {
        kinds[i] = 4
        dvals[i] = d
      }
      PInt64(v) => {
        kinds[i] = 5
        ivals[i] = v
      }
      PUInt(v) => {
        kinds[i] = 6
        ivals[i] = v.to_int64()
      }
      PFloat(v) => {
        kinds[i] = 7
        dvals[i] = v.to_double()
      }
      PObject(o) => {
        kinds[i] = 8
        objs[i] = gobject_or_none(o)
      }
      PBoxed(b) => {
        kinds[i] = 9
        boxes[i] = boxed_or_none(b)
      }
      PEnum(v) => {
        kinds[i] = 10
        ivals[i] = v.to_int64()
      }
      PFlags(v) => {
        kinds[i] = 11
        ivals[i] = v.to_int64()
      }
      PVariant(v) => {
        kinds[i] = 12
        boxes[i] = boxed_or_none(v)
      }
    }
  }
  let res = adopt_gobject(
    linux_object_new_with_properties_ffi(
      ty.raw(),
      names,
      kinds,
      ivals,
      dvals,
      svals,
      objs,
      boxes,
    ),
  )
  for i in 0..<n {
    keep_alive_string(names[i])
    keep_alive_string(svals[i])
    keep_alive_gobject(objs[i])
    keep_alive_boxed(boxes[i])
  }
  res
}

///|
#borrow(names, gvals)
extern "C" fn linux_object_new_with_gvalues_ffi(
  ty : UInt64,
  names : FixedArray[String],
  gvals : FixedArray[BoxedHandle],
) -> NullableHandle = "linux_object_new_with_gvalues"

///|
/// Create a new instance of `ty` passing construct-only / initial `@GObject.Value`
/// handles (`g_object_new_with_properties`).
pub fn new_object_with_gvalues(
  ty : GType,
  props : Array[(String, BoxedHandle)],
) -> GObjectHandle? {
  if props.is_empty() {
    return new_object(ty)
  }
  let n = props.length()
  let names = FixedArray::makei(n, fn(i) { props[i].0 })
  let gvals = FixedArray::makei(n, fn(i) { props[i].1 })
  let res = adopt_gobject(
    linux_object_new_with_gvalues_ffi(ty.raw(), names, gvals),
  )
  for i in 0..<n {
    keep_alive_string(names[i])
    keep_alive_boxed(gvals[i])
  }
  res
}

///|
/// Typed per-instance state table bound to GObject lifetime via
/// `g_object_set_qdata_full`. Entries are automatically removed when the
/// object is disposed/finalized.
pub struct InstanceStateKey[T] {
  priv name : String
  priv entries : Map[UInt64, T]
}

///|
pub fn[T] InstanceStateKey::new(name : String) -> InstanceStateKey[T] {
  { name, entries: Map([]), }
}

///|
pub fn[T, O : IsGObject] InstanceStateKey::set(
  self : InstanceStateKey[T],
  obj : O,
  value : T,
) -> Unit {
  let h = obj.as_gobject()
  let addr = h.addr()
  if addr == 0UL {
    return
  }
  let entries = self.entries
  linux_object_set_qdata_cleanup_ffi(h, self.name, fn(g) { g() }, fn() {
    entries.remove(addr)
  })
  keep_alive_gobject(h)
  keep_alive_string(self.name)
  self.entries.set(addr, value)
}

///|
pub fn[T, O : IsGObject] InstanceStateKey::get(
  self : InstanceStateKey[T],
  obj : O,
) -> T? {
  let addr = obj.as_gobject().addr()
  self.entries.get(addr)
}

///|
pub fn[T, O : IsGObject] InstanceStateKey::get_or_init(
  self : InstanceStateKey[T],
  obj : O,
  init : () -> T,
) -> T {
  match self.get(obj) {
    Some(v) => v
    None => {
      let v = init()
      self.set(obj, v)
      v
    }
  }
}

///|
pub fn[T, O : IsGObject] InstanceStateKey::remove(
  self : InstanceStateKey[T],
  obj : O,
) -> Unit {
  let h = obj.as_gobject()
  linux_object_clear_qdata_ffi(h, self.name)
  keep_alive_gobject(h)
  keep_alive_string(self.name)
}

///|
pub fn[T] InstanceStateKey::len(self : InstanceStateKey[T]) -> Int32 {
  self.entries.length()
}
