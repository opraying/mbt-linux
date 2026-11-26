///|
/// - **Overlay**: sum-view
///
/// Hand-written idiomatic helpers and algebraic `ValueView` for `JavaScriptCore`
/// (never overwritten by `LinuxTools`).

///|
/// Pattern-matchable algebraic view over a `@JavaScriptCore.Value`.
pub(all) enum ValueView {
  Undefined
  Null
  Boolean(Bool)
  Number(Double)
  String(String)
  Array(Value)
  Function(Value)
  Object(Value)
}

///|
/// Classify `self` into a pattern-matchable `ValueView`.
pub fn Value::view(self : Value) -> ValueView {
  if self.is_undefined() {
    Undefined
  } else if self.is_null() {
    Null
  } else if self.is_boolean() {
    Boolean(self.to_boolean())
  } else if self.is_number() {
    Number(self.to_double())
  } else if self.is_string() {
    String(self.to_str())
  } else if self.is_array() {
    Array(self)
  } else if self.is_function() {
    Function(self)
  } else {
    Object(self)
  }
}

///|
/// Evaluate NUL-terminated `script` in `self` (`length = -1L`), optionally
/// tagging `source_uri` and `line_number` for stack traces.
pub fn Context::eval(
  self : Context,
  script : String,
  source_uri? : String,
  line_number~ : UInt32 = 1U,
) -> Value {
  match source_uri {
    Some(uri) => self.evaluate_with_source_uri(script, -1L, uri, line_number)
    None => self.evaluate(script, -1L)
  }
}

///|
/// Evaluate `script` in `self` and raise `@LinuxRuntime.GError` if a JS
/// exception is thrown (clearing the exception on `self`).
pub fn Context::try_eval(
  self : Context,
  script : String,
  source_uri? : String,
  line_number~ : UInt32 = 1U,
) -> Value raise @LinuxRuntime.GError {
  self.clear_exception()
  let val = self.eval(script, source_uri?, line_number~)
  match self.exception() {
    Some(exc) => {
      let msg = exc.report()
      self.clear_exception()
      raise @LinuxRuntime.GError::new("jsc-error-quark", 1, msg)
    }
    None => val
  }
}

///|
/// Evaluate `script` in `self` via `try_eval` and convert the result to `String`.
pub fn Context::eval_to_string(
  self : Context,
  script : String,
) -> String raise @LinuxRuntime.GError {
  self.try_eval(script).to_str()
}

///|
/// Return `Some(b)` if `self` is a JS boolean, else `None`.
pub fn Value::as_bool_opt(self : Value) -> Bool? {
  if self.is_boolean() {
    Some(self.to_boolean())
  } else {
    None
  }
}

///|
/// Return `Some(n)` if `self` is a JS number, else `None`.
pub fn Value::as_int_opt(self : Value) -> Int32? {
  if self.is_number() {
    Some(self.to_int32())
  } else {
    None
  }
}

///|
/// Return `Some(x)` if `self` is a JS number, else `None`.
pub fn Value::as_double_opt(self : Value) -> Double? {
  if self.is_number() {
    Some(self.to_double())
  } else {
    None
  }
}

///|
/// Return `Some(s)` if `self` is a JS string, else `None`.
pub fn Value::as_string_opt(self : Value) -> String? {
  if self.is_string() {
    Some(self.to_str())
  } else {
    None
  }
}

///|
/// Serialize `self` as compact JSON (`indent = 0`).
pub fn Value::to_json_compact(self : Value) -> String {
  self.to_json(0U)
}
