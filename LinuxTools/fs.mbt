///|
#borrow(path)
extern "C" fn gtools_file_exists_ffi(path : String) -> Int32 = "gtools_file_exists"

///|
#borrow(path)
extern "C" fn gtools_read_bytes_ffi(path : String) -> Bytes = "gtools_read_bytes"

///|
#borrow(b)
extern "C" fn gtools_slice_to_string_ffi(
  b : Bytes,
  start : Int32,
  end : Int32,
  unescape : Int32,
) -> String = "gtools_slice_to_string"

///|
#borrow(path)
extern "C" fn gtools_read_utf8_file_ffi(path : String) -> String = "gtools_read_utf8_file"

///|
#borrow(path, contents)
extern "C" fn gtools_write_utf8_file_ffi(
  path : String,
  contents : String,
) -> Int32 = "gtools_write_utf8_file"

///|
#borrow(path)
extern "C" fn gtools_mkdir_p_ffi(path : String) -> Int32 = "gtools_mkdir_p"

///|
#borrow(link_path, target_rel)
extern "C" fn gtools_symlink_ffi(
  link_path : String,
  target_rel : String,
) -> Int32 = "gtools_symlink"

///|
#borrow(path)
extern "C" fn gtools_unlink_ffi(path : String) -> Int32 = "gtools_unlink"

///|
#borrow(path)
extern "C" fn gtools_file_fingerprint_ffi(path : String) -> String = "gtools_file_fingerprint"

///|
#borrow(path)
extern "C" fn gtools_list_dir_ffi(path : String) -> String = "gtools_list_dir"

///|
extern "C" fn gtools_now_us_ffi() -> Int64 = "gtools_now_us"

///|
pub fn file_exists(path : String) -> Bool {
  gtools_file_exists_ffi(path) != 0
}

///|
pub fn read_bytes(path : String) -> Bytes {
  gtools_read_bytes_ffi(path)
}

///|
/// Decode `b[start:end]` as UTF-8, optionally decoding XML entities.
pub fn bytes_slice(
  b : Bytes,
  start : Int32,
  end : Int32,
  unescape : Bool,
) -> String {
  gtools_slice_to_string_ffi(b, start, end, if unescape { 1 } else { 0 })
}

///|
pub fn read_utf8_file(path : String) -> Result[String, String] {
  if !file_exists(path) {
    Err("read failed: \{path}")
  } else {
    Ok(gtools_read_utf8_file_ffi(path))
  }
}

///|
pub fn write_utf8_file(
  path : String,
  contents : String,
) -> Result[Unit, String] {
  let rc = gtools_write_utf8_file_ffi(path, contents)
  if rc == 0 {
    Ok(())
  } else {
    Err("write failed: \{path} rc=\{rc}")
  }
}

///|
pub fn mkdir_p(path : String) -> Unit {
  ignore(gtools_mkdir_p_ffi(path))
}

///|
pub fn symlink(link_path : String, target_rel : String) -> Result[Unit, String] {
  let rc = gtools_symlink_ffi(link_path, target_rel)
  if rc == 0 {
    Ok(())
  } else {
    Err("symlink failed: \{link_path} -> \{target_rel}")
  }
}

///|
pub fn unlink(path : String) -> Unit {
  ignore(gtools_unlink_ffi(path))
}

///|
pub fn file_fingerprint(path : String) -> String {
  gtools_file_fingerprint_ffi(path)
}

///|
/// Sorted directory entries.
pub fn list_dir(path : String) -> Array[String] {
  let out : Array[String] = []
  for line in gtools_list_dir_ffi(path).split("\n") {
    let s = line.to_owned()
    if s != "" {
      out.push(s)
    }
  }
  out.sort()
  out
}

///|
pub fn now_us() -> Int64 {
  gtools_now_us_ffi()
}

///|
pub fn fmt_ms(us : Int64) -> String {
  let ms = us / 1000L
  "\{ms}ms"
}
