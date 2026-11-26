///|
extern "C" fn linux_null_string_ffi() -> String = "linux_null_string"

///|
#borrow(s)
extern "C" fn linux_is_null_string_ffi(s : String) -> Bool = "linux_is_null_string"

///|
#borrow(s)
extern "C" fn linux_string_to_utf8_bytes_ffi(s : String) -> Bytes = "linux_string_to_utf8_bytes"

///|
#borrow(s)
extern "C" fn linux_string_to_utf8_cstr_ffi(s : String) -> Bytes = "linux_string_to_utf8_cstr"

///|
#borrow(b)
extern "C" fn linux_utf8_bytes_to_string_ffi(b : Bytes) -> String = "linux_utf8_bytes_to_string"

///|
/// `String?` → the `String` a C stub expects. `None` becomes an immortal
/// sentinel string that the stub passes to C as `NULL` (compared by identity,
/// so it can never collide with real text, including the empty string).
pub fn string_or_null(s : String?) -> String {
  match s {
    Some(x) => x
    None => linux_null_string_ffi()
  }
}

///|
/// A `String` returned by a C stub → `String?`: the `None` sentinel (C `NULL`)
/// becomes `None`.
pub fn string_or_none(s : String) -> String? {
  if linux_is_null_string_ffi(s) {
    None
  } else {
    Some(s)
  }
}

///|
/// UTF-8 encoding of `s` (no trailing NUL). Unpaired surrogates become
/// U+FFFD. MoonBit strings are UTF-16; GLib text is UTF-8.
pub fn utf8_bytes(s : String) -> Bytes {
  linux_string_to_utf8_bytes_ffi(s)
}

///|
/// Decode UTF-8 `bytes` (malformed sequences become U+FFFD).
pub fn string_from_utf8(bytes : Bytes) -> String {
  linux_utf8_bytes_to_string_ffi(bytes)
}

///|
/// UTF-8 encoding of `s` plus a trailing NUL: a C string, for hand-written
/// bindings that pass `const char *` as `Bytes`.
pub fn utf8_cstr(s : String) -> Bytes {
  linux_string_to_utf8_cstr_ffi(s)
}

///|
extern "C" fn linux_null_strv_ffi() -> FixedArray[String] = "linux_null_strv"

///|
#borrow(arr)
extern "C" fn linux_is_null_strv_ffi(arr : FixedArray[String]) -> Bool = "linux_is_null_strv"

///|
#borrow(arr)
extern "C" fn linux_keep_alive_strv_ffi(arr : FixedArray[String]) -> Unit = "linux_keep_alive_strv"

///|
pub fn keep_alive_strv(arr : FixedArray[String]) -> Unit {
  linux_keep_alive_strv_ffi(arr)
}

///|
/// `ArrayView[String]?` -> `FixedArray[String]` sentinel for C `char **` FFI stubs.
pub fn strv_or_null(arr : ArrayView[String]?) -> FixedArray[String] {
  match arr {
    Some(xs) => FixedArray::makei(xs.length(), fn(i) { xs[i] })
    None => linux_null_strv_ffi()
  }
}

///|
/// Convert `ArrayView[String]` to `FixedArray[String]` for C `char **` FFI stubs.
pub fn strv_from_array(arr : ArrayView[String]) -> FixedArray[String] {
  FixedArray::makei(arr.length(), fn(i) { arr[i] })
}

///|
/// Convert a `FixedArray[String]` returned by C to `Array[String]?`.
pub fn strv_or_none(arr : FixedArray[String]) -> Array[String]? {
  if linux_is_null_strv_ffi(arr) {
    None
  } else {
    Some(Array::from_fixed_array(arr))
  }
}

///|
/// Convert a `FixedArray[String]` returned by C to `Array[String]`.
pub fn strv_to_array(arr : FixedArray[String]) -> Array[String] {
  Array::from_fixed_array(arr)
}

///|
#borrow(b)
extern "C" fn linux_gbytes_new_from_bytes_ffi(b : Bytes) -> BoxedHandle = "linux_gbytes_new_from_bytes"

///|
#borrow(b)
extern "C" fn linux_gbytes_new_from_bytes_slice_ffi(
  b : Bytes,
  off : Int32,
  len : Int32,
) -> BoxedHandle = "linux_gbytes_new_from_bytes_slice"

///|
#borrow(h)
extern "C" fn linux_gbytes_to_bytes_ffi(h : BoxedHandle) -> Bytes = "linux_gbytes_to_bytes"

///|
#borrow(h)
extern "C" fn linux_gvariant_get_string_ffi(h : BoxedHandle) -> String = "linux_gvariant_get_string"

///|
pub fn gbytes_from_bytes(b : Bytes) -> BoxedHandle {
  let h = linux_gbytes_new_from_bytes_ffi(b)
  keep_alive_bytes_internal(b)
  h
}

///|
/// Create a `GBytes` copying directly from a `BytesView` slice (no intermediate `Bytes`).
pub fn gbytes_from_bytes_view(view : BytesView) -> BoxedHandle {
  let data = view.data()
  defer keep_alive_bytes_internal(data)
  linux_gbytes_new_from_bytes_slice_ffi(
    data,
    view.start_offset(),
    view.length(),
  )
}

///|
pub fn gbytes_to_bytes(h : BoxedHandle) -> Bytes {
  let b = linux_gbytes_to_bytes_ffi(h)
  keep_alive_boxed(h)
  b
}

///|
pub fn gvariant_get_string(h : BoxedHandle) -> String {
  let s = linux_gvariant_get_string_ffi(h)
  keep_alive_boxed(h)
  s
}

///|
#borrow(b)
extern "C" fn linux_keep_alive_bytes_ffi(b : Bytes) -> Unit = "linux_keep_alive_bytes"

///|
#borrow(buf)
extern "C" fn linux_keep_alive_fixed_bytes_ffi(buf : FixedArray[Byte]) -> Unit = "linux_keep_alive_bytes"

///|
extern "C" fn linux_null_bytes_ffi() -> Bytes = "linux_null_bytes"

///|
fn keep_alive_bytes_internal(b : Bytes) -> Unit {
  linux_keep_alive_bytes_ffi(b)
}

///|
/// Keep `b` alive across `#borrow` FFI calls.
pub fn keep_alive_bytes(b : Bytes) -> Unit {
  linux_keep_alive_bytes_ffi(b)
}

///|
/// Keep `buf` alive across `#borrow` FFI calls.
pub fn keep_alive_fixed_bytes(buf : FixedArray[Byte]) -> Unit {
  linux_keep_alive_fixed_bytes_ffi(buf)
}

///|
/// Convert `Bytes?` to a borrowed `Bytes` or the C `NULL` sentinel.
pub fn bytes_or_null(b : Bytes?) -> Bytes {
  match b {
    Some(x) => x
    None => linux_null_bytes_ffi()
  }
}

///|
/// Convert a `FixedArray[NullableHandle]` returned from `GList`/`GSList` of
/// `GObject` elements into a typed `Array[T]`.
pub fn[T] glist_objects_to_array(
  arr : FixedArray[NullableHandle],
  ctor : (GObjectHandle) -> T,
) -> Array[T] {
  let out : Array[T] = Array(capacity=arr.length())
  for h in arr {
    match clone_gobject(h) {
      Some(obj) => out.push(ctor(obj))
      None => ()
    }
  }
  out
}
