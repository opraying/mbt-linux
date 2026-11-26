///|
#borrow(obj, name, v)
extern "C" fn linux_set_property_string_ffi(
  obj : GObjectHandle,
  name : String,
  v : String,
) -> Unit = "linux_set_property_string"

///|
#borrow(obj, name)
extern "C" fn linux_get_property_string_ffi(
  obj : GObjectHandle,
  name : String,
) -> String = "linux_get_property_string"

///|
#borrow(obj, name)
extern "C" fn linux_set_property_int_ffi(
  obj : GObjectHandle,
  name : String,
  v : Int32,
) -> Unit = "linux_set_property_int"

///|
#borrow(obj, name)
extern "C" fn linux_get_property_int_ffi(
  obj : GObjectHandle,
  name : String,
) -> Int32 = "linux_get_property_int"

///|
#borrow(obj, name)
extern "C" fn linux_set_property_uint_ffi(
  obj : GObjectHandle,
  name : String,
  v : UInt32,
) -> Unit = "linux_set_property_uint"

///|
#borrow(obj, name)
extern "C" fn linux_get_property_uint_ffi(
  obj : GObjectHandle,
  name : String,
) -> UInt32 = "linux_get_property_uint"

///|
#borrow(obj, name)
extern "C" fn linux_set_property_int64_ffi(
  obj : GObjectHandle,
  name : String,
  v : Int64,
) -> Unit = "linux_set_property_int64"

///|
#borrow(obj, name)
extern "C" fn linux_get_property_int64_ffi(
  obj : GObjectHandle,
  name : String,
) -> Int64 = "linux_get_property_int64"

///|
#borrow(obj, name)
extern "C" fn linux_set_property_bool_ffi(
  obj : GObjectHandle,
  name : String,
  v : Bool,
) -> Unit = "linux_set_property_bool"

///|
#borrow(obj, name)
extern "C" fn linux_get_property_bool_ffi(
  obj : GObjectHandle,
  name : String,
) -> Bool = "linux_get_property_bool"

///|
#borrow(obj, name)
extern "C" fn linux_set_property_double_ffi(
  obj : GObjectHandle,
  name : String,
  v : Double,
) -> Unit = "linux_set_property_double"

///|
#borrow(obj, name)
extern "C" fn linux_get_property_double_ffi(
  obj : GObjectHandle,
  name : String,
) -> Double = "linux_get_property_double"

///|
#borrow(obj, name, v)
extern "C" fn linux_set_property_object_ffi(
  obj : GObjectHandle,
  name : String,
  v : GObjectHandle,
) -> Unit = "linux_set_property_object"

///|
#borrow(obj, name)
extern "C" fn linux_get_property_object_ffi(
  obj : GObjectHandle,
  name : String,
) -> NullableHandle = "linux_get_property_object"

///|
#borrow(obj, name)
extern "C" fn linux_set_property_float_ffi(
  obj : GObjectHandle,
  name : String,
  v : Float,
) -> Unit = "linux_set_property_float"

///|
#borrow(obj, name)
extern "C" fn linux_get_property_float_ffi(
  obj : GObjectHandle,
  name : String,
) -> Float = "linux_get_property_float"

///|
#borrow(obj, name)
extern "C" fn linux_set_property_enum_ffi(
  obj : GObjectHandle,
  name : String,
  v : Int32,
) -> Unit = "linux_set_property_enum"

///|
#borrow(obj, name)
extern "C" fn linux_get_property_enum_ffi(
  obj : GObjectHandle,
  name : String,
) -> Int32 = "linux_get_property_enum"

///|
#borrow(obj, name)
extern "C" fn linux_set_property_flags_ffi(
  obj : GObjectHandle,
  name : String,
  v : UInt32,
) -> Unit = "linux_set_property_flags"

///|
#borrow(obj, name)
extern "C" fn linux_get_property_flags_ffi(
  obj : GObjectHandle,
  name : String,
) -> UInt32 = "linux_get_property_flags"

///|
#borrow(obj, name, v)
extern "C" fn linux_set_property_boxed_ffi(
  obj : GObjectHandle,
  name : String,
  v : BoxedHandle,
) -> Unit = "linux_set_property_boxed"

///|
#borrow(obj, name)
extern "C" fn linux_get_property_boxed_ffi(
  obj : GObjectHandle,
  name : String,
) -> NullableHandle = "linux_get_property_boxed"

///|
#borrow(obj, name, v)
extern "C" fn linux_set_property_variant_ffi(
  obj : GObjectHandle,
  name : String,
  v : BoxedHandle,
) -> Unit = "linux_set_property_variant"

///|
#borrow(obj, name)
extern "C" fn linux_get_property_variant_ffi(
  obj : GObjectHandle,
  name : String,
) -> NullableHandle = "linux_get_property_variant"

///|
/// Set a `string` property by name (`g_object_set_property`).
pub fn[T : IsGObject] set_property_string(
  obj : T,
  name : String,
  value : String?,
) -> Unit {
  let h = obj.as_gobject()
  linux_set_property_string_ffi(h, name, string_or_null(value))
  keep_alive_gobject(h)
}

///|
/// Read a `string` property by name. `None` when the property is NULL.
pub fn[T : IsGObject] get_property_string(obj : T, name : String) -> String? {
  let h = obj.as_gobject()
  let r = linux_get_property_string_ffi(h, name)
  keep_alive_gobject(h)
  string_or_none(r)
}

///|
pub fn[T : IsGObject] set_property_int(
  obj : T,
  name : String,
  value : Int32,
) -> Unit {
  let h = obj.as_gobject()
  linux_set_property_int_ffi(h, name, value)
  keep_alive_gobject(h)
}

///|
pub fn[T : IsGObject] get_property_int(obj : T, name : String) -> Int32 {
  let h = obj.as_gobject()
  let r = linux_get_property_int_ffi(h, name)
  keep_alive_gobject(h)
  r
}

///|
pub fn[T : IsGObject] set_property_uint(
  obj : T,
  name : String,
  value : UInt32,
) -> Unit {
  let h = obj.as_gobject()
  linux_set_property_uint_ffi(h, name, value)
  keep_alive_gobject(h)
}

///|
pub fn[T : IsGObject] get_property_uint(obj : T, name : String) -> UInt32 {
  let h = obj.as_gobject()
  let r = linux_get_property_uint_ffi(h, name)
  keep_alive_gobject(h)
  r
}

///|
pub fn[T : IsGObject] set_property_int64(
  obj : T,
  name : String,
  value : Int64,
) -> Unit {
  let h = obj.as_gobject()
  linux_set_property_int64_ffi(h, name, value)
  keep_alive_gobject(h)
}

///|
pub fn[T : IsGObject] get_property_int64(obj : T, name : String) -> Int64 {
  let h = obj.as_gobject()
  let r = linux_get_property_int64_ffi(h, name)
  keep_alive_gobject(h)
  r
}

///|
pub fn[T : IsGObject] set_property_bool(
  obj : T,
  name : String,
  value : Bool,
) -> Unit {
  let h = obj.as_gobject()
  linux_set_property_bool_ffi(h, name, value)
  keep_alive_gobject(h)
}

///|
pub fn[T : IsGObject] get_property_bool(obj : T, name : String) -> Bool {
  let h = obj.as_gobject()
  let r = linux_get_property_bool_ffi(h, name)
  keep_alive_gobject(h)
  r
}

///|
pub fn[T : IsGObject] set_property_double(
  obj : T,
  name : String,
  value : Double,
) -> Unit {
  let h = obj.as_gobject()
  linux_set_property_double_ffi(h, name, value)
  keep_alive_gobject(h)
}

///|
pub fn[T : IsGObject] get_property_double(obj : T, name : String) -> Double {
  let h = obj.as_gobject()
  let r = linux_get_property_double_ffi(h, name)
  keep_alive_gobject(h)
  r
}

///|
/// Set an object-valued property (`None` clears it).
pub fn[T : IsGObject, V : IsGObject] set_property_object(
  obj : T,
  name : String,
  value : V?,
) -> Unit {
  let h = obj.as_gobject()
  let v = match value {
    Some(x) => x.as_gobject()
    None => gobject_or_none(None)
  }
  linux_set_property_object_ffi(h, name, v)
  keep_alive_gobject(h)
  keep_alive_gobject(v)
}

///|
/// Read an object-valued property as a plain handle.
pub fn[T : IsGObject] get_property_object(
  obj : T,
  name : String,
) -> GObjectHandle? {
  let h = obj.as_gobject()
  let r = adopt_gobject(linux_get_property_object_ffi(h, name))
  keep_alive_gobject(h)
  r
}

///|
pub fn[T : IsGObject] set_property_float(
  obj : T,
  name : String,
  value : Float,
) -> Unit {
  let h = obj.as_gobject()
  linux_set_property_float_ffi(h, name, value)
  keep_alive_gobject(h)
}

///|
pub fn[T : IsGObject] get_property_float(obj : T, name : String) -> Float {
  let h = obj.as_gobject()
  let r = linux_get_property_float_ffi(h, name)
  keep_alive_gobject(h)
  r
}

///|
pub fn[T : IsGObject] set_property_enum(
  obj : T,
  name : String,
  value : Int32,
) -> Unit {
  let h = obj.as_gobject()
  linux_set_property_enum_ffi(h, name, value)
  keep_alive_gobject(h)
}

///|
pub fn[T : IsGObject] get_property_enum(obj : T, name : String) -> Int32 {
  let h = obj.as_gobject()
  let r = linux_get_property_enum_ffi(h, name)
  keep_alive_gobject(h)
  r
}

///|
pub fn[T : IsGObject] set_property_flags(
  obj : T,
  name : String,
  value : UInt32,
) -> Unit {
  let h = obj.as_gobject()
  linux_set_property_flags_ffi(h, name, value)
  keep_alive_gobject(h)
}

///|
pub fn[T : IsGObject] get_property_flags(obj : T, name : String) -> UInt32 {
  let h = obj.as_gobject()
  let r = linux_get_property_flags_ffi(h, name)
  keep_alive_gobject(h)
  r
}

///|
pub fn[T : IsGObject] set_property_boxed(
  obj : T,
  name : String,
  value : BoxedHandle?,
) -> Unit {
  let h = obj.as_gobject()
  let b = boxed_or_none(value)
  linux_set_property_boxed_ffi(h, name, b)
  keep_alive_gobject(h)
  keep_alive_boxed(b)
}

///|
pub fn[T : IsGObject] get_property_boxed(
  obj : T,
  name : String,
) -> BoxedHandle? {
  let h = obj.as_gobject()
  let r = adopt_boxed(linux_get_property_boxed_ffi(h, name))
  keep_alive_gobject(h)
  r
}

///|
pub fn[T : IsGObject] set_property_variant(
  obj : T,
  name : String,
  value : BoxedHandle?,
) -> Unit {
  let h = obj.as_gobject()
  let b = boxed_or_none(value)
  linux_set_property_variant_ffi(h, name, b)
  keep_alive_gobject(h)
  keep_alive_boxed(b)
}

///|
pub fn[T : IsGObject] get_property_variant(
  obj : T,
  name : String,
) -> BoxedHandle? {
  let h = obj.as_gobject()
  let r = adopt_boxed(linux_get_property_variant_ffi(h, name))
  keep_alive_gobject(h)
  r
}
