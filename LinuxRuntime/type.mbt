///|
#borrow(name)
extern "C" fn linux_type_from_name_ffi(name : String) -> UInt64 = "linux_type_from_name"

///|
extern "C" fn linux_type_name_ffi(ty : UInt64) -> String = "linux_type_name"

///|
extern "C" fn linux_type_is_a_ffi(ty : UInt64, parent : UInt64) -> Bool = "linux_type_is_a"

///|
/// A `GType`. `GType::invalid()` is `G_TYPE_INVALID` (0).
pub struct GType(UInt64)

///|
pub fn GType::from_raw(raw : UInt64) -> GType {
  GType(raw)
}

///|
pub fn GType::raw(self : GType) -> UInt64 {
  self.0
}

///|
pub fn GType::invalid() -> GType {
  GType(0UL)
}

///|
pub fn GType::is_invalid(self : GType) -> Bool {
  self.0 == 0UL
}

///|
/// `g_type_from_name`. `None` when no such type is registered yet (a class
/// registers on its first `get_type()` call).
pub fn GType::from_name(name : String) -> GType? {
  let raw = linux_type_from_name_ffi(name)
  if raw == 0UL {
    None
  } else {
    Some(GType(raw))
  }
}

///|
/// `g_type_name`: `"GtkButton"`. Empty for the invalid type.
pub fn GType::name(self : GType) -> String {
  match string_or_none(linux_type_name_ffi(self.0)) {
    Some(n) => n
    None => ""
  }
}

///|
/// `g_type_is_a`.
pub fn GType::is_a(self : GType, parent : GType) -> Bool {
  linux_type_is_a_ffi(self.0, parent.0)
}

///|
pub fn GType::none() -> GType {
  GType(4UL)
}

///|
pub fn GType::boolean() -> GType {
  GType(20UL)
}

///|
pub fn GType::int() -> GType {
  GType(24UL)
}

///|
pub fn GType::uint() -> GType {
  GType(28UL)
}

///|
pub fn GType::int64() -> GType {
  GType(40UL)
}

///|
pub fn GType::uint64() -> GType {
  GType(44UL)
}

///|
pub fn GType::float() -> GType {
  GType(56UL)
}

///|
pub fn GType::double() -> GType {
  GType(60UL)
}

///|
pub fn GType::string() -> GType {
  GType(64UL)
}

///|
pub fn GType::pointer() -> GType {
  GType(68UL)
}

///|
pub fn GType::boxed() -> GType {
  GType(72UL)
}

///|
pub fn GType::object() -> GType {
  GType(80UL)
}

///|
pub fn GType::variant() -> GType {
  GType(84UL)
}

///|
pub impl Eq for GType with fn equal(self, other) {
  self.0 == other.0
}

///|
pub extend GType with Eq::{equal, not_equal}

///|
pub impl Hash for GType with fn hash_combine(self, hasher) {
  hasher.combine(self.0)
}

///|
pub extend GType with Hash::{hash_combine, hash}

///|
pub impl Show for GType with fn output(self, logger) {
  if self.0 == 0UL {
    logger.write_string("GType(invalid)")
  } else {
    logger.write_string("GType(\{self.name()})")
  }
}

///|
pub extend GType with Show::{output, to_string}

///|
pub impl @debug.Debug for GType with fn to_repr(self) {
  @debug.Repr::literal(self.to_string())
}

///|
pub extend GType with @debug.Debug::{to_repr}
