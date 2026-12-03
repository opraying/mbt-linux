///|
/// - **Overlay**: sum-view
///
/// Hand-written idiomatic helpers for `GLib` (never overwritten by `LinuxTools`).

///|
/// Create a `GLib.GBytes` copying `data`.
pub fn GBytes::from_bytes(data : Bytes) -> GBytes {
  GBytes::from_boxed(@LinuxRuntime.gbytes_from_bytes(data))
}

///|
/// Create a `GLib.GBytes` copying a `BytesView` slice with zero intermediate allocation.
pub fn GBytes::from_bytes_view(data : BytesView) -> GBytes {
  GBytes::from_boxed(@LinuxRuntime.gbytes_from_bytes_view(data))
}

///|
/// Copy the contents of `self` into a MoonBit `Bytes`.
pub fn GBytes::to_bytes(self : GBytes) -> Bytes {
  @LinuxRuntime.gbytes_to_bytes(self.as_boxed())
}

///|
fn clamp_gbytes_offset(offset : Int32, len : UInt64) -> UInt64 {
  if offset <= 0 {
    0UL
  } else {
    let u = offset.to_uint64()
    if u > len {
      len
    } else {
      u
    }
  }
}

///|
/// Return a zero-copy sub-`GBytes` view clamped to `[start, end)`
/// (`gbytes[start:end]`).
#alias("_[_:_]")
pub fn GBytes::clamped_view(
  self : GBytes,
  start~ : Int32 = 0,
  end? : Int32,
) -> GBytes {
  let len = self.size()
  let lo = clamp_gbytes_offset(start, len)
  let hi = match end {
    None => len
    Some(e) => clamp_gbytes_offset(e, len)
  }
  let hi = if hi > lo { hi } else { lo }
  self.new_from_bytes(lo, hi - lo)
}

///|
/// Create a `GVariant` holding a string.
pub fn Variant::from_string(s : String) -> Variant {
  Variant::new_string(s)
}

///|
/// Create a `GVariant` holding a signed 32-bit integer.
pub fn Variant::from_int32(v : Int32) -> Variant {
  Variant::new_int32(v)
}

///|
/// Create a `GVariant` holding a signed 64-bit integer.
pub fn Variant::from_int64(v : Int64) -> Variant {
  Variant::new_int64(v)
}

///|
/// Create a `GVariant` holding a boolean.
pub fn Variant::from_bool(v : Bool) -> Variant {
  Variant::new_boolean(v)
}

///|
/// Create a `GVariant` holding a `Double`.
pub fn Variant::from_double(v : Double) -> Variant {
  Variant::new_double(v)
}

///|
/// Extract a `String` if `self` has type `"s"`, else `None`.
pub fn Variant::as_string(self : Variant) -> String? {
  if self.type_string() == "s" {
    Some(@LinuxRuntime.gvariant_get_string(self.as_boxed()))
  } else {
    None
  }
}

///|
/// Extract an `Int` if `self` has type `"i"`, else `None`.
pub fn Variant::as_int32(self : Variant) -> Int32? {
  if self.type_string() == "i" {
    Some(self.int32())
  } else {
    None
  }
}

///|
/// Extract an `Int64` if `self` has type `"x"`, else `None`.
pub fn Variant::as_int64(self : Variant) -> Int64? {
  if self.type_string() == "x" {
    Some(self.int64())
  } else {
    None
  }
}

///|
/// Extract a `Bool` if `self` has type `"b"`, else `None`.
pub fn Variant::as_bool(self : Variant) -> Bool? {
  if self.type_string() == "b" {
    Some(self.boolean())
  } else {
    None
  }
}

///|
/// Extract a `Double` if `self` has type `"d"`, else `None`.
pub fn Variant::as_double(self : Variant) -> Double? {
  if self.type_string() == "d" {
    Some(self.double())
  } else {
    None
  }
}

///|
/// Build a `GVariant` string array (`as`) from `items`.
pub fn Variant::from_strv(items : ArrayView[String]) -> Variant {
  let b = VariantBuilder::new(VariantType::new("as"))
  for s in items {
    b.add_value(Variant::new_string(s))
  }
  b.end()
}

///|
/// Extract an `Array[String]` if `self` has type `"as"`, else `None`.
pub fn Variant::as_strv(self : Variant) -> Array[String]? {
  if self.type_string() != "as" {
    return None
  }
  let n = self.n_children().to_int()
  let out : Array[String] = Array(capacity=n)
  for i in 0..<n {
    match self.get_child_value(i.to_uint64()).as_string() {
      Some(s) => out.push(s)
      None => return None
    }
  }
  Some(out)
}

///|
/// Build an `a{sv}` D-Bus / GSettings property dictionary `GVariant`.
pub fn Variant::from_dict(entries : ArrayView[(String, Variant)]) -> Variant {
  let b = VariantBuilder::new(VariantType::new("a{sv}"))
  for pair in entries {
    let entry = Variant::new_dict_entry(
      Variant::new_string(pair.0),
      Variant::new_variant(pair.1),
    )
    b.add_value(entry)
  }
  b.end()
}

///|
/// Extract an `a{sv}` `GVariant` dictionary as a `Map[String, Variant]`.
pub fn Variant::as_dict(self : Variant) -> Map[String, Variant]? {
  if self.type_string() != "a{sv}" {
    return None
  }
  let n = self.n_children().to_int()
  let out : Map[String, Variant] = Map([])
  for i in 0..<n {
    let entry = self.get_child_value(i.to_uint64())
    match entry.get_child_value(0UL).as_string() {
      Some(k) => out.set(k, entry.get_child_value(1UL).variant())
      None => return None
    }
  }
  Some(out)
}

///|
/// Build a tuple `GVariant` from `items` (empty array produces unit `()`).
pub fn Variant::from_tuple(items : ArrayView[Variant]) -> Variant {
  if items.is_empty() {
    return VariantBuilder::new(VariantType::new("()")).end()
  }
  let b = VariantBuilder::new(VariantType::new("r"))
  for v in items {
    b.add_value(v)
  }
  b.end()
}

///|
/// Trait for MoonBit types convertible into a `GLib.Variant`.
pub(open) trait ToVariant {
  fn to_variant(Self) -> Variant
}

///|
pub impl ToVariant for Variant with fn to_variant(self) {
  self
}

///|
pub extend Variant with ToVariant::{to_variant}

///|
pub impl ToVariant for String with fn to_variant(self) {
  Variant::new_string(self)
}

///|
pub impl ToVariant for Int32 with fn to_variant(self) {
  Variant::new_int32(self)
}

///|
pub impl ToVariant for Int64 with fn to_variant(self) {
  Variant::new_int64(self)
}

///|
pub impl ToVariant for UInt32 with fn to_variant(self) {
  Variant::new_uint32(self)
}

///|
pub impl ToVariant for UInt64 with fn to_variant(self) {
  Variant::new_uint64(self)
}

///|
pub impl ToVariant for Bool with fn to_variant(self) {
  Variant::new_boolean(self)
}

///|
pub impl ToVariant for Double with fn to_variant(self) {
  Variant::new_double(self)
}

///|
pub impl ToVariant for Array[String] with fn to_variant(self) {
  Variant::from_strv(self)
}

///|
pub impl ToVariant for BytesView with fn to_variant(self) {
  let ty = VariantType::new("ay")
  let arg_0 = ty.as_boxed()
  let arg_1 = @LinuxRuntime.gbytes_from_bytes_view(self)
  defer @LinuxRuntime.keep_alive_boxed(arg_0)
  defer @LinuxRuntime.keep_alive_boxed(arg_1)
  let raw = c_g_variant_new_from_bytes_constructor_Variant(arg_0, arg_1, true)
  match @LinuxRuntime.adopt_boxed(raw) {
    Some(h) => Variant::from_boxed(h)
    None => abort("unexpected NULL from g_variant_new_from_bytes")
  }
}

///|
pub impl ToVariant for Map[String, Variant] with fn to_variant(self) {
  let entries : Array[(String, Variant)] = Array(capacity=self.length())
  self.each(fn(k, v) { entries.push((k, v)) })
  Variant::from_dict(entries)
}

///|
/// Algebraic view over a `GLib.Variant` value for ergonomic pattern matching.
pub(all) enum VariantView {
  Bool(Bool)
  Byte(Byte)
  Int16(Int16)
  UInt16(UInt16)
  Int32(Int32)
  UInt32(UInt32)
  Int64(Int64)
  UInt64(UInt64)
  Double(Double)
  String(String)
  Bytes(Bytes)
  Strv(Array[String])
  Dict(Map[String, Variant])
  Array(Array[Variant])
  Tuple(Array[Variant])
  Boxed(Variant)
  Other(String, Variant)
}

///|
/// Index a child element of a container `Variant` (`v[i]` -> `get_child_value`).
#alias("_[_]")
pub fn Variant::at(self : Variant, index : Int32) -> Variant {
  self.get_child_value(index.to_uint64())
}

///|
/// Lazy `Iter[Variant]` over direct children of a container `Variant`.
pub fn Variant::iter(self : Variant) -> Iter[Variant] {
  let n = self.n_children().to_int()
  let mut i = 0
  Iter(
    fn() {
      if i < n {
        let v = self.get_child_value(i.to_uint64())
        i += 1
        Some(v)
      } else {
        None
      }
    },
    size_hint=n,
  )
}

///|
/// Decode `self` into an algebraic `VariantView` for pattern matching.
pub fn Variant::view(self : Variant) -> VariantView {
  let ts = self.type_string()
  match ts {
    "b" => Bool(self.boolean())
    "y" => Byte(self.byte())
    "n" => Int16(self.int16())
    "q" => UInt16(self.uint16())
    "i" => Int32(self.int32())
    "u" => UInt32(self.uint32())
    "x" => Int64(self.int64())
    "t" => UInt64(self.uint64())
    "d" => Double(self.double())
    "s" => String(@LinuxRuntime.gvariant_get_string(self.as_boxed()))
    "ay" => Bytes(self.data_as_bytes())
    "as" =>
      match self.as_strv() {
        Some(arr) => Strv(arr)
        None => Other(ts, self)
      }
    "a{sv}" =>
      match self.as_dict() {
        Some(m) => Dict(m)
        None => Other(ts, self)
      }
    "v" => Boxed(self.variant())
    _ =>
      match self.classify() {
        VariantClass::GArray => Array(self.iter().collect())
        VariantClass::Tuple => Tuple(self.iter().collect())
        _ => Other(ts, self)
      }
  }
}

///|
/// Build an `a{sv}` dictionary `GVariant` from heterogeneous `&ToVariant` entries.
pub fn Variant::dict_of(entries : ArrayView[(String, &ToVariant)]) -> Variant {
  let b = VariantBuilder::new(VariantType::new("a{sv}"))
  for pair in entries {
    let entry = Variant::new_dict_entry(
      Variant::new_string(pair.0),
      Variant::new_variant(pair.1.to_variant()),
    )
    b.add_value(entry)
  }
  b.end()
}

///|
/// Build a tuple `GVariant` from heterogeneous `&ToVariant` items
/// (empty array produces unit `()`).
pub fn Variant::tuple_of(items : ArrayView[&ToVariant]) -> Variant {
  if items.is_empty() {
    return VariantBuilder::new(VariantType::new("()")).end()
  }
  let b = VariantBuilder::new(VariantType::new("r"))
  for item in items {
    b.add_value(item.to_variant())
  }
  b.end()
}

///|
/// Trait for MoonBit byte/string sources convertible into `GLib.GBytes` or `Bytes`.
pub(open) trait ToBytes {
  fn to_gbytes(Self) -> GBytes
  fn to_bytes(Self) -> Bytes = _
}

///|
impl ToBytes with fn to_bytes(self) {
  self.to_gbytes().to_bytes()
}

///|
pub impl ToBytes for GBytes with fn to_gbytes(self) {
  self
}

///|
pub impl ToBytes for GBytes with fn to_bytes(self) {
  GBytes::to_bytes(self)
}

///|
pub extend GBytes with ToBytes::{to_gbytes}

///|
pub impl ToBytes for Bytes with fn to_gbytes(self) {
  GBytes::from_bytes(self)
}

///|
pub impl ToBytes for Bytes with fn to_bytes(self) {
  self
}

///|
pub impl ToBytes for String with fn to_gbytes(self) {
  GBytes::from_bytes(@LinuxRuntime.utf8_bytes(self))
}

///|
pub impl ToBytes for String with fn to_bytes(self) {
  @LinuxRuntime.utf8_bytes(self)
}

///|
pub impl ToBytes for BytesView with fn to_gbytes(self) {
  GBytes::from_bytes_view(self)
}

///|
pub impl ToBytes for BytesView with fn to_bytes(self) {
  self.to_owned()
}

///|
/// Format `self` using GLib's `g_variant_print` textual syntax.
pub fn Variant::print_text(
  self : Variant,
  type_annotate~ : Bool = false,
) -> String {
  self.print(type_annotate)
}

///|
/// Load INI data from a UTF-8 MoonBit `String` (using exact UTF-8 byte length).
pub fn KeyFile::load_from_string(
  self : KeyFile,
  data : String,
  flags~ : KeyFileFlags = KeyFileFlags::none(),
) -> Unit raise @LinuxRuntime.GError {
  let byte_len = @LinuxRuntime.utf8_bytes(data).length().to_uint64()
  ignore(self.load_from_data(data, byte_len, flags~))
}

///|
/// Create a `GVariant` byte array (`ay`) from `Bytes`.
pub fn Variant::from_bytes(bytes : Bytes) -> Variant {
  Variant::new_from_bytes(VariantType::new("ay"), bytes, true)
}

///|
/// Extract `Bytes` if `self` has type `"ay"`, else `None`.
pub fn Variant::as_bytes(self : Variant) -> Bytes? {
  if self.type_string() == "ay" {
    Some(self.data_as_bytes())
  } else {
    None
  }
}

///|
/// Create a `GVariant` D-Bus object path (`o`).
pub fn Variant::from_object_path(path : String) -> Variant {
  Variant::new_object_path(path)
}

///|
/// Extract an object path `String` if `self` has type `"o"`, else `None`.
pub fn Variant::as_object_path(self : Variant) -> String? {
  if self.type_string() == "o" {
    Some(@LinuxRuntime.gvariant_get_string(self.as_boxed()))
  } else {
    None
  }
}

///|
/// Create a `GVariant` Unix FD index (`h`).
pub fn Variant::from_handle(h : Int32) -> Variant {
  Variant::new_handle(h)
}

///|
/// Extract a handle index `Int` if `self` has type `"h"`, else `None`.
pub fn Variant::as_handle(self : Variant) -> Int32? {
  if self.type_string() == "h" {
    Some(self.handle())
  } else {
    None
  }
}

///|
pub fn Variant::from_uint32(v : UInt32) -> Variant {
  Variant::new_uint32(v)
}

///|
pub fn Variant::as_uint32(self : Variant) -> UInt32? {
  if self.type_string() == "u" {
    Some(self.uint32())
  } else {
    None
  }
}

///|
pub fn Variant::from_uint64(v : UInt64) -> Variant {
  Variant::new_uint64(v)
}

///|
pub fn Variant::as_uint64(self : Variant) -> UInt64? {
  if self.type_string() == "t" {
    Some(self.uint64())
  } else {
    None
  }
}

///|
/// Extract the elements of a tuple `GVariant` (`(...)`), or `None` if `self` is not a tuple.
pub fn Variant::as_tuple(self : Variant) -> Array[Variant]? {
  let ts = self.type_string()
  if !ts.has_prefix("(") {
    return None
  }
  let n = self.n_children().to_int()
  let out : Array[Variant] = Array(capacity=n)
  for i in 0..<n {
    out.push(self.get_child_value(i.to_uint64()))
  }
  Some(out)
}

///|
/// Build an `a{sa{sv}}` nested dictionary `GVariant` (e.g. `org.freedesktop.DBus.ObjectManager.GetManagedObjects`).
pub fn Variant::from_nested_dict(
  entries : Array[(String, Array[(String, Variant)])],
) -> Variant {
  let b = VariantBuilder::new(VariantType::new("a{sa{sv}}"))
  for pair in entries {
    let entry = Variant::new_dict_entry(
      Variant::new_string(pair.0),
      Variant::from_dict(pair.1),
    )
    b.add_value(entry)
  }
  b.end()
}

///|
/// Extract an `a{sa{sv}}` nested dictionary `GVariant`.
pub fn Variant::as_nested_dict(
  self : Variant,
) -> Map[String, Map[String, Variant]]? {
  if self.type_string() != "a{sa{sv}}" {
    return None
  }
  let n = self.n_children().to_int()
  let out : Map[String, Map[String, Variant]] = Map([])
  for i in 0..<n {
    let entry = self.get_child_value(i.to_uint64())
    match
      (
        entry.get_child_value(0UL).as_string(),
        entry.get_child_value(1UL).as_dict(),
      ) {
      (Some(k), Some(inner)) => out.set(k, inner)
      _ => return None
    }
  }
  Some(out)
}

///|
pub impl ToVariant for Bytes with fn to_variant(self) {
  Variant::from_bytes(self)
}

///|
#borrow(data, out)
extern "C" fn c_glib_checksum_bytes(
  alg : Int32,
  data : Bytes,
  len : Int32,
  out : FixedArray[Byte],
  expected_len : Int32,
) -> Int32 = "mbt_glib_checksum_bytes"

///|
#borrow(key, data, out)
extern "C" fn c_glib_hmac_bytes(
  alg : Int32,
  key : Bytes,
  key_len : Int32,
  data : Bytes,
  data_len : Int32,
  out : FixedArray[Byte],
  expected_len : Int32,
) -> Int32 = "mbt_glib_hmac_bytes"

///|
#borrow(out)
extern "C" fn c_linux_random_bytes(
  out : FixedArray[Byte],
  len : Int32,
) -> Int32 = "mbt_linux_random_bytes"

///|
fn digest_bytes(alg : ChecksumType, out_len : Int32, data : Bytes) -> Bytes {
  let out = FixedArray::make(out_len, b'\x00')
  let rc = c_glib_checksum_bytes(
    alg.to_raw(),
    data,
    data.length(),
    out,
    out_len,
  )
  @LinuxRuntime.keep_alive_bytes(data)
  @LinuxRuntime.keep_alive_fixed_bytes(out)
  if rc != 0 {
    abort("GLib digest failed")
  }
  Bytes::from_array(out)
}

///|
fn hmac_bytes(
  alg : ChecksumType,
  out_len : Int32,
  key : Bytes,
  data : Bytes,
) -> Bytes {
  let out = FixedArray::make(out_len, b'\x00')
  let rc = c_glib_hmac_bytes(
    alg.to_raw(),
    key,
    key.length(),
    data,
    data.length(),
    out,
    out_len,
  )
  @LinuxRuntime.keep_alive_bytes(key)
  @LinuxRuntime.keep_alive_bytes(data)
  @LinuxRuntime.keep_alive_fixed_bytes(out)
  if rc != 0 {
    abort("GLib HMAC failed")
  }
  Bytes::from_array(out)
}

///|
/// Compute the raw 20-byte SHA-1 digest of `data`.
pub fn sha1(data : Bytes) -> Bytes {
  digest_bytes(ChecksumType::Sha1, 20, data)
}

///|
/// Compute the raw 32-byte SHA-256 digest of `data`.
pub fn sha256(data : Bytes) -> Bytes {
  digest_bytes(ChecksumType::Sha256, 32, data)
}

///|
/// Compute the raw 48-byte SHA-384 digest of `data`.
pub fn sha384(data : Bytes) -> Bytes {
  digest_bytes(ChecksumType::Sha384, 48, data)
}

///|
/// Compute the raw 64-byte SHA-512 digest of `data`.
pub fn sha512(data : Bytes) -> Bytes {
  digest_bytes(ChecksumType::Sha512, 64, data)
}

///|
/// Compute the raw 20-byte HMAC-SHA1 digest of `data` using `key`.
pub fn hmac_sha1(key : Bytes, data : Bytes) -> Bytes {
  hmac_bytes(ChecksumType::Sha1, 20, key, data)
}

///|
/// Compute the raw 32-byte HMAC-SHA256 digest of `data` using `key`.
pub fn hmac_sha256(key : Bytes, data : Bytes) -> Bytes {
  hmac_bytes(ChecksumType::Sha256, 32, key, data)
}

///|
/// Compute the raw 48-byte HMAC-SHA384 digest of `data` using `key`.
pub fn hmac_sha384(key : Bytes, data : Bytes) -> Bytes {
  hmac_bytes(ChecksumType::Sha384, 48, key, data)
}

///|
/// Compute the raw 64-byte HMAC-SHA512 digest of `data` using `key`.
pub fn hmac_sha512(key : Bytes, data : Bytes) -> Bytes {
  hmac_bytes(ChecksumType::Sha512, 64, key, data)
}

///|
/// Read `len` cryptographically secure random bytes from `/dev/urandom`.
pub fn random_bytes(len : Int32) -> Bytes {
  if len <= 0 {
    return Bytes::make(0, b'\x00')
  }
  let out = FixedArray::make(len, b'\x00')
  let rc = c_linux_random_bytes(out, len)
  @LinuxRuntime.keep_alive_fixed_bytes(out)
  if rc != 0 {
    abort("GLib::random_bytes failed")
  }
  Bytes::from_array(out)
}

///|
fn normalize_locale_tag(raw : String) -> String? {
  let no_mod : StringView = match raw.find("@") {
    Some(i) => raw[:i]
    None => raw[:]
  }
  let base : StringView = match no_mod.find(".") {
    Some(i) => no_mod[:i]
    None => no_mod
  }
  let trimmed = base.trim().to_owned()
  if trimmed.is_empty() || trimmed == "C" || trimmed == "POSIX" {
    None
  } else {
    Some(trimmed.replace_all(old="_", new="-"))
  }
}

///|
/// Return the normalized BCP-47-style user locale tag (e.g. `"en-US"`),
/// inspecting `LC_ALL`, `LC_TIME`, `LC_NUMERIC`, `LC_MESSAGES`, `LANG`,
/// then `get_language_names()`, and falling back to `"en-US"`.
pub fn user_locale() -> String {
  for key in ["LC_ALL", "LC_TIME", "LC_NUMERIC", "LC_MESSAGES", "LANG"] {
    match getenv(key) {
      Some(v) =>
        match normalize_locale_tag(v) {
          Some(loc) => return loc
          None => ()
        }
      None => ()
    }
  }
  for name in get_language_names() {
    match normalize_locale_tag(name) {
      Some(loc) => return loc
      None => ()
    }
  }
  "en-US"
}

///|
#borrow(kf)
extern "C" fn c_glib_key_file_to_bytes(kf : @LinuxRuntime.BoxedHandle) -> Bytes = "mbt_glib_key_file_to_bytes"

///|
/// Serialize `self` to UTF-8 INI `Bytes` (`g_key_file_to_data`).
pub fn KeyFile::to_bytes(self : KeyFile) -> Bytes raise @LinuxRuntime.GError {
  let h = self.as_boxed()
  let out = c_glib_key_file_to_bytes(h)
  @LinuxRuntime.keep_alive_boxed(h)
  @LinuxRuntime.check_gerror()
  out
}

///|
const APP_PREFS_GROUP : String = "prefs"

///|
/// Persistent INI key-value store backed by `GLib.KeyFile`,
/// `GLib.get_user_config_dir()`, and atomic `GLib.file_set_contents`.
pub struct AppPrefs {
  priv kf : KeyFile
  priv path : String
}

///|
/// Open an INI preferences store at `<user_config_dir>/<app_id>/prefs.ini`
/// (or `<dir>/prefs.ini` when `dir` is provided). Missing or unreadable files
/// start empty without raising.
pub fn AppPrefs::open(app_id : String, dir? : String) -> AppPrefs {
  let safe_id = if app_id.is_empty() { "app" } else { app_id }
  let base_dir = match dir {
    Some(d) => d
    None => build_filenamev([get_user_config_dir(), safe_id])
  }
  let path = build_filenamev([base_dir, "prefs.ini"])
  let kf = KeyFile::new()
  ignore(kf.load_from_file(path)) catch {
    _ => ()
  }
  { kf, path, }
}

///|
/// Return the backing INI file path.
pub fn AppPrefs::path(self : AppPrefs) -> String {
  self.path
}

///|
/// Read a string value from `self`, returning `None` if missing or invalid.
pub fn AppPrefs::get_string(
  self : AppPrefs,
  key : String,
  group~ : String = APP_PREFS_GROUP,
) -> String? {
  Some(self.kf.get_string(group, key)) catch {
    _ => None
  }
}

///|
/// Store a string value in `self` (call `save()` to persist atomically).
pub fn AppPrefs::set_string(
  self : AppPrefs,
  key : String,
  value : String,
  group~ : String = APP_PREFS_GROUP,
) -> Unit {
  self.kf.set_string(group, key, value)
}

///|
/// Read an integer value from `self`, returning `None` if missing or invalid.
pub fn AppPrefs::get_int(
  self : AppPrefs,
  key : String,
  group~ : String = APP_PREFS_GROUP,
) -> Int32? {
  Some(self.kf.get_integer(group, key)) catch {
    _ => None
  }
}

///|
/// Store an integer value in `self` (call `save()` to persist atomically).
pub fn AppPrefs::set_int(
  self : AppPrefs,
  key : String,
  value : Int32,
  group~ : String = APP_PREFS_GROUP,
) -> Unit {
  self.kf.set_integer(group, key, value)
}

///|
/// Read a boolean value from `self`, returning `None` if missing or invalid.
pub fn AppPrefs::get_bool(
  self : AppPrefs,
  key : String,
  group~ : String = APP_PREFS_GROUP,
) -> Bool? {
  Some(self.kf.get_boolean(group, key)) catch {
    _ => None
  }
}

///|
/// Store a boolean value in `self` (call `save()` to persist atomically).
pub fn AppPrefs::set_bool(
  self : AppPrefs,
  key : String,
  value : Bool,
  group~ : String = APP_PREFS_GROUP,
) -> Unit {
  self.kf.set_boolean(group, key, value)
}

///|
/// Remove `key` from `self` if present (call `save()` to persist).
pub fn AppPrefs::remove(
  self : AppPrefs,
  key : String,
  group~ : String = APP_PREFS_GROUP,
) -> Unit {
  ignore(self.kf.remove_key(group, key)) catch {
    _ => ()
  }
}

///|
/// Atomically persist `self` to disk using `g_file_set_contents`, creating
/// parent directories if needed.
pub fn AppPrefs::save(self : AppPrefs) -> Unit raise @LinuxRuntime.GError {
  let parent = path_get_dirname(self.path)
  if !parent.is_empty() {
    ignore(mkdir_with_parents(parent, 0o700))
  }
  let data = self.kf.to_bytes()
  ignore(file_set_contents(self.path, data))
}

///|
#borrow(filename)
extern "C" fn c_glib_file_get_contents(filename : String) -> Bytes = "mbt_glib_file_get_contents"

///|
extern "C" fn c_glib_uname_info() -> FixedArray[String] = "mbt_glib_uname_info"

///|
extern "C" fn c_glib_executable_path() -> String = "mbt_glib_executable_path"

///|
/// Read the entire contents of `filename` into `Bytes` (`g_file_get_contents`).
pub fn file_get_contents(filename : String) -> Bytes raise @LinuxRuntime.GError {
  let out = c_glib_file_get_contents(filename)
  @LinuxRuntime.keep_alive_string(filename)
  @LinuxRuntime.check_gerror()
  out
}

///|
/// Return the Linux host's trimmed non-empty machine ID from `/etc/machine-id`
/// (falling back to `/var/lib/dbus/machine-id`), or `None` if unavailable.
pub fn machine_id() -> String? {
  for path in ["/etc/machine-id", "/var/lib/dbus/machine-id"] {
    let content : String? = try {
      let bytes = file_get_contents(path)
      let trimmed = @LinuxRuntime.string_from_utf8(bytes).trim().to_owned()
      if trimmed.is_empty() {
        None
      } else {
        Some(trimmed)
      }
    } catch {
      _ => None
    }
    match content {
      Some(_) => return content
      None => ()
    }
  }
  None
}

///|
/// Return `(sysname, release, machine)` from POSIX `uname(2)`, or `None` if
/// unavailable on the current platform.
pub fn uname_info() -> (String, String, String)? {
  match @LinuxRuntime.strv_or_none(c_glib_uname_info()) {
    Some(arr) =>
      if arr.length() >= 3 {
        Some((arr[0], arr[1], arr[2]))
      } else {
        None
      }
    None => None
  }
}

///|
#borrow(filename, data)
extern "C" fn c_glib_file_set_contents_slice(
  filename : String,
  data : Bytes,
  off : Int32,
  len : Int32,
) -> Int32 = "mbt_glib_file_set_contents_slice"

///|
/// Atomically write a `BytesView` slice to `filename` (`g_file_set_contents`)
/// without allocating an intermediate `Bytes` buffer.
pub fn file_set_contents_view(
  filename : String,
  data : BytesView,
) -> Bool raise @LinuxRuntime.GError {
  let raw = data.data()
  defer @LinuxRuntime.keep_alive_string(filename)
  defer @LinuxRuntime.keep_alive_bytes(raw)
  let ok = c_glib_file_set_contents_slice(
    filename,
    raw,
    data.start_offset(),
    data.length(),
  )
  @LinuxRuntime.check_gerror()
  ok != 0
}

///|
/// Open a directory stream at `path` (`g_dir_open(path, 0, error)`).
pub fn Dir::open_path(path : String) -> Dir raise @LinuxRuntime.GError {
  Dir::open_(path, 0U)
}

///|
/// Return the next entry name in `self` (`None` at end of directory).
pub fn Dir::read_name_opt(self : Dir) -> String? {
  self.read_name()
}

///|
/// Open `path`, execute `f(dir)`, and close `dir` unconditionally via `defer`.
pub fn[R] with_dir(path : String, f : (Dir) -> R raise?) -> R raise {
  let dir = Dir::open_path(path)
  defer dir.close()
  f(dir)
}

///|
/// Read all entry names from `path`, closing the directory stream automatically.
pub fn Dir::list_names(
  path : String,
) -> Array[String] raise @LinuxRuntime.GError {
  let dir = Dir::open_path(path)
  defer dir.close()
  let names : Array[String] = []
  while true {
    match dir.read_name_opt() {
      Some(name) => names.push(name)
      None => break
    }
  }
  names
}

///|
/// Return the current process's executable path (`/proc/self/exe` on Linux,
/// `_NSGetExecutablePath` on macOS), or `None` if unavailable.
pub fn executable_path() -> String? {
  @LinuxRuntime.string_or_none(c_glib_executable_path())
}
