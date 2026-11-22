///|
extern "C" fn linux_gerror_pending_ffi() -> Bool = "linux_gerror_pending"

///|
extern "C" fn linux_gerror_clear_ffi() -> Unit = "linux_gerror_clear"

///|
extern "C" fn linux_gerror_domain_ffi() -> UInt = "linux_gerror_domain"

///|
extern "C" fn linux_gerror_code_ffi() -> Int = "linux_gerror_code"

///|
extern "C" fn linux_gerror_message_ffi() -> String = "linux_gerror_message"

///|
extern "C" fn linux_gerror_domain_name_ffi() -> String = "linux_gerror_domain_name"

///|
extern "C" fn linux_stash_gerror_addr_ffi(raw : UInt64) -> Unit = "linux_stash_gerror_addr"

///|
/// A GLib `GError`: domain quark, its string (`"g-file-error-quark"`), the
/// domain-specific code and the human-readable message. Raised by every
/// generated method whose C function takes a `GError **`.
#derive(Eq, Debug)
pub(all) suberror GError {
  Failed(domain~ : UInt, domain_name~ : String, code~ : Int, message~ : String)
}

///|
pub extend GError with Eq::{equal, not_equal}

///|
pub extend GError with @debug.Debug::{to_repr}

///|
/// `g-file-error-quark (4): No such file or directory`
pub impl Show for GError with output(self, logger) {
  match self {
    Failed(domain_name~, code~, message~, ..) =>
      logger.write_string("\{domain_name} (\{code}): \{message}")
  }
}

///|
pub extend GError with Show::{output, to_string}

///|
/// The error message (`GError.message`).
pub fn GError::message(self : GError) -> String {
  match self {
    Failed(message~, ..) => message
  }
}

///|
/// The domain-specific error code (`GError.code`).
pub fn GError::code(self : GError) -> Int {
  match self {
    Failed(code~, ..) => code
  }
}

///|
/// The error domain as a string (`g_quark_to_string(GError.domain)`).
pub fn GError::domain_name(self : GError) -> String {
  match self {
    Failed(domain_name~, ..) => domain_name
  }
}

///|
/// Check whether this `GError` matches a given domain name and error code.
pub fn GError::matches(self : GError, domain : String, code : Int) -> Bool {
  match self {
    Failed(domain_name~, code=c, ..) => domain_name == domain && c == code
  }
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
      domain=linux_gerror_domain_ffi(),
      domain_name=linux_gerror_domain_name_ffi(),
      code=linux_gerror_code_ffi(),
      message=linux_gerror_message_ffi(),
    )
    linux_gerror_clear_ffi()
    raise err
  }
}
