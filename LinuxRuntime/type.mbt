///|
#borrow(name)
extern "C" fn linux_type_from_name_ffi(name : String) -> UInt64 = "linux_type_from_name"

///|
extern "C" fn linux_type_name_ffi(ty : UInt64) -> String = "linux_type_name"

///|
extern "C" fn linux_type_is_a_ffi(ty : UInt64, parent : UInt64) -> Bool = "linux_type_is_a"

///|
/// A `GType`. `GType::invalid()` is `G_TYPE_INVALID` (0).
pub struct GType {
  priv raw : UInt64
}

///|
pub fn GType::from_raw(raw : UInt64) -> GType {
  { raw, }
}

///|
pub fn GType::raw(self : GType) -> UInt64 {
  self.raw
}

///|
pub fn GType::invalid() -> GType {
  { raw: 0UL }
}

///|
pub fn GType::is_invalid(self : GType) -> Bool {
  self.raw == 0UL
}

///|
/// `g_type_from_name`. `None` when no such type is registered yet (a class
/// registers on its first `get_type()` call).
pub fn GType::from_name(name : String) -> GType? {
  let raw = linux_type_from_name_ffi(name)
  if raw == 0UL {
    None
  } else {
    Some({ raw, })
  }
}

///|
/// `g_type_name`: `"GtkButton"`. Empty for the invalid type.
pub fn GType::name(self : GType) -> String {
  match string_or_none(linux_type_name_ffi(self.raw)) {
    Some(n) => n
    None => ""
  }
}

///|
/// `g_type_is_a`.
pub fn GType::is_a(self : GType, parent : GType) -> Bool {
  linux_type_is_a_ffi(self.raw, parent.raw)
}

///|
pub fn GType::none() -> GType {
  { raw: 4UL }
}

///|
pub fn GType::boolean() -> GType {
  { raw: 20UL }
}

///|
pub fn GType::int() -> GType {
  { raw: 24UL }
}

///|
pub fn GType::uint() -> GType {
  { raw: 28UL }
}

///|
pub fn GType::int64() -> GType {
  { raw: 40UL }
}

///|
pub fn GType::uint64() -> GType {
  { raw: 44UL }
}

///|
pub fn GType::float() -> GType {
  { raw: 56UL }
}

///|
pub fn GType::double() -> GType {
  { raw: 60UL }
}

///|
pub fn GType::string() -> GType {
  { raw: 64UL }
}

///|
pub fn GType::pointer() -> GType {
  { raw: 68UL }
}

///|
pub fn GType::boxed() -> GType {
  { raw: 72UL }
}

///|
pub fn GType::object() -> GType {
  { raw: 80UL }
}

///|
pub fn GType::variant() -> GType {
  { raw: 84UL }
}

///|
pub impl Eq for GType with equal(self, other) {
  self.raw == other.raw
}

///|
pub extend GType with Eq::{equal, not_equal}

///|
pub impl Hash for GType with hash_combine(self, hasher) {
  hasher.combine(self.raw)
}

///|
pub extend GType with Hash::{hash_combine, hash}

///|
pub impl Show for GType with output(self, logger) {
  if self.raw == 0UL {
    logger.write_string("GType(invalid)")
  } else {
    logger.write_string("GType(\{self.name()})")
  }
}

///|
pub extend GType with Show::{output, to_string}

///|
pub impl @debug.Debug for GType with to_repr(self) {
  @debug.Repr::literal(self.to_string())
}

///|
pub extend GType with @debug.Debug::{to_repr}
