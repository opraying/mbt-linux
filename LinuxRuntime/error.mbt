///|
extern "C" fn linux_gerror_pending_ffi() -> Bool = "linux_gerror_pending"

///|
extern "C" fn linux_gerror_clear_ffi() -> Unit = "linux_gerror_clear"

///|
extern "C" fn linux_gerror_domain_ffi() -> UInt32 = "linux_gerror_domain"

///|
extern "C" fn linux_gerror_code_ffi() -> Int32 = "linux_gerror_code"

///|
extern "C" fn linux_gerror_message_ffi() -> String = "linux_gerror_message"

///|
extern "C" fn linux_gerror_domain_name_ffi() -> String = "linux_gerror_domain_name"

///|
extern "C" fn linux_stash_gerror_addr_ffi(raw : UInt64) -> Unit = "linux_stash_gerror_addr"

///|
#borrow(s)
extern "C" fn linux_quark_from_string_ffi(s : String) -> UInt32 = "linux_quark_from_string"

///|
/// A GLib `GError`: domain (`"g-io-error-quark"`), domain-specific code,
/// human-readable message and the domain quark. Raised by every generated
/// method whose C function takes a `GError **`.
#derive(Eq, Debug)
pub(all) suberror GError {
  Failed(domain~ : String, code~ : Int32, message~ : String, quark~ : UInt32)
}

///|
pub extend GError with Eq::{equal, not_equal}

///|
pub extend GError with @debug.Debug::{to_repr}

///|
/// `g-file-error-quark (4): No such file or directory`
pub impl Show for GError with fn output(self, logger) {
  match self {
    Failed(domain~, code~, message~, ..) =>
      logger.write_string("\{domain} (\{code}): \{message}")
  }
}

///|
pub extend GError with Show::{output, to_string}

///|
/// Build a `GError` for `domain` (a quark string such as `"g-io-error-quark"`).
pub fn GError::new(domain : String, code : Int32, message : String) -> GError {
  Failed(domain~, code~, message~, quark=linux_quark_from_string_ffi(domain))
}

///|
/// The error message (`GError.message`).
pub fn GError::message(self : GError) -> String {
  match self {
    Failed(message~, ..) => message
  }
}

///|
/// The domain-specific error code (`GError.code`).
pub fn GError::code(self : GError) -> Int32 {
  match self {
    Failed(code~, ..) => code
  }
}

///|
/// The error domain as a string (`g_quark_to_string(GError.domain)`, e.g.
/// `"g-io-error-quark"`).
pub fn GError::domain(self : GError) -> String {
  match self {
    Failed(domain~, ..) => domain
  }
}

///|
/// The domain quark (`GError.domain`).
pub fn GError::quark(self : GError) -> UInt32 {
  match self {
    Failed(quark~, ..) => quark
  }
}

///|
/// Check whether this `GError` matches a given domain name and error code.
pub fn GError::matches(self : GError, domain : String, code : Int32) -> Bool {
  match self {
    Failed(domain=d, code=c, ..) => d == domain && c == code
  }
}

///|
const G_IO_ERROR : String = "g-io-error-quark"

///|
const G_DBUS_ERROR : String = "g-dbus-error-quark"

///|
/// `G_IO_ERROR_CANCELLED`: the operation was cancelled (including implicit
/// cancellation when the MoonBit task awaiting it is cancelled).
pub fn GError::is_cancelled(self : GError) -> Bool {
  self.matches(G_IO_ERROR, 19)
}

///|
/// `G_IO_ERROR_TIMED_OUT`, `G_DBUS_ERROR_TIMEOUT` / `G_DBUS_ERROR_TIMED_OUT`,
/// or a timeout raised by `with_timeout`.
pub fn GError::is_timeout(self : GError) -> Bool {
  self.matches(G_IO_ERROR, 24) ||
  self.matches(G_DBUS_ERROR, 12) ||
  self.matches(G_DBUS_ERROR, 20)
}

///|
/// `G_IO_ERROR_NOT_SUPPORTED`, `G_DBUS_ERROR_NOT_SUPPORTED`,
/// `G_DBUS_ERROR_SERVICE_UNKNOWN` or `G_DBUS_ERROR_UNKNOWN_METHOD` (e.g. a
/// missing XDG portal). The library floor is a load-time requirement, so
/// there is no "API too new" case on Linux.
pub fn GError::is_unavailable(self : GError) -> Bool {
  self.matches(G_IO_ERROR, 15) ||
  self.matches(G_DBUS_ERROR, 7) ||
  self.matches(G_DBUS_ERROR, 2) ||
  self.matches(G_DBUS_ERROR, 19)
}

///|
/// Take ownership of a raw `GError *` (as an address) and make it the pending
/// error. For hand-written bindings; generated stubs stash their own.
pub fn stash_gerror(raw : UInt64) -> Unit {
  linux_stash_gerror_addr_ffi(raw)
}

///|
/// Drop a pending error without raising it.
pub fn clear_gerror() -> Unit {
  linux_gerror_clear_ffi()
}

///|
/// Raise the pending `GError`, if any, and clear it. Generated wrappers call
/// this right after a `GError **` function returns.
pub fn check_gerror() -> Unit raise GError {
  if linux_gerror_pending_ffi() {
    let err = GError::Failed(
      domain=linux_gerror_domain_name_ffi(),
      code=linux_gerror_code_ffi(),
      message=linux_gerror_message_ffi(),
      quark=linux_gerror_domain_ffi(),
    )
    linux_gerror_clear_ffi()
    raise err
  }
}
