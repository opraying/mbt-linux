///|
/// - **Overlay**: c-procedural
///
/// Hand-written headless-safe helpers for `Secret` (`libsecret-1`).

///|
#borrow(name, attr_names)
extern "C" fn c_secret_schema_for_attributes(
  name : String,
  flags : UInt,
  attr_names : FixedArray[String],
) -> @LinuxRuntime.NullableHandle = "mbt_secret_schema_for_attributes"

///|
#borrow(schema, keys, vals, collection, label, password, cancel)
extern "C" fn c_secret_password_store_attrs_sync(
  schema : @LinuxRuntime.BoxedHandle,
  keys : FixedArray[String],
  vals : FixedArray[String],
  collection : String,
  label : String,
  password : String,
  cancel : @LinuxRuntime.GObjectHandle,
) -> Bool = "mbt_secret_password_store_attrs_sync"

///|
#borrow(schema, keys, vals, cancel)
extern "C" fn c_secret_password_lookup_attrs_sync(
  schema : @LinuxRuntime.BoxedHandle,
  keys : FixedArray[String],
  vals : FixedArray[String],
  cancel : @LinuxRuntime.GObjectHandle,
) -> String = "mbt_secret_password_lookup_attrs_sync"

///|
#borrow(schema, keys, vals, cancel)
extern "C" fn c_secret_password_clear_attrs_sync(
  schema : @LinuxRuntime.BoxedHandle,
  keys : FixedArray[String],
  vals : FixedArray[String],
  cancel : @LinuxRuntime.GObjectHandle,
) -> Bool = "mbt_secret_password_clear_attrs_sync"

///|
fn unavailable_service_error() -> @LinuxRuntime.GError {
  // G_DBUS_ERROR_SERVICE_UNKNOWN = 2 -> GError::is_unavailable() == true
  @LinuxRuntime.GError::new(
    "g-dbus-error-quark",
    2,
    "Secret Service (org.freedesktop.secrets) is not available",
  )
}

///|
fn split_attributes(
  attributes : ArrayView[(String, String)],
) -> (FixedArray[String], FixedArray[String]) {
  let n = attributes.length()
  let keys = FixedArray::makei(n, fn(i) { attributes[i].0 })
  let vals = FixedArray::makei(n, fn(i) { attributes[i].1 })
  (keys, vals)
}

///|
/// Return `true` when a D-Bus Secret Service (`org.freedesktop.secrets`)
/// currently owns a name on the session bus.
///
/// Safe in headless SSH/Docker environments: uses `DBusCallFlags::no_auto_start()`
/// with a short 500 ms timeout and returns `false` without hanging when no
/// session bus or keyring daemon is running.
pub fn is_service_available() -> Bool {
  try {
    let conn = @Gio.bus_get_sync(@Gio.BusType::Session)
    let reply = conn.call_sync(
      Some("org.freedesktop.DBus"),
      "/org/freedesktop/DBus",
      "org.freedesktop.DBus",
      "NameHasOwner",
      Some(@GLib.Variant::tuple_of(["org.freedesktop.secrets"])),
      Some(@GLib.VariantType::new("(b)")),
      @Gio.DBusCallFlags::no_auto_start(),
      500,
    )
    reply.get_child_value(0UL).as_bool().unwrap_or(false)
  } catch {
    _ => false
  }
}

///|
/// Build a `Secret.Schema` whose attributes are all `SchemaAttributeType::GString`.
pub fn Schema::for_attributes(
  name : String,
  attribute_names : ArrayView[String],
  flags? : SchemaFlags = SchemaFlags::none(),
) -> Schema {
  let attrs = FixedArray::makei(attribute_names.length(), fn(i) {
    attribute_names[i]
  })
  let raw = c_secret_schema_for_attributes(name, flags.raw, attrs)
  @LinuxRuntime.keep_alive_string(name)
  @LinuxRuntime.keep_alive_strv(attrs)
  Schema::from_boxed(@LinuxRuntime.adopt_boxed(raw).unwrap())
}

///|
fn resolve_schema(
  schema : Schema?,
  schema_name : String,
  attributes : ArrayView[(String, String)],
) -> Schema {
  match schema {
    Some(s) => s
    None => {
      let names : Array[String] = Array(capacity=attributes.length())
      for pair in attributes {
        names.push(pair.0)
      }
      Schema::for_attributes(schema_name, names)
    }
  }
}

///|
/// Store a password in the Secret Service, raising `GError` immediately
/// if no D-Bus Secret Service is running (never hangs in headless/SSH/Docker).
pub fn try_password_store(
  attributes : ArrayView[(String, String)],
  label : String,
  password : String,
  schema? : Schema,
  schema_name? : String = "org.opraying.linux.secret",
  collection? : String = COLLECTION_DEFAULT,
  cancellable? : &@Gio.IsCancellable,
) -> Bool raise @LinuxRuntime.GError {
  if !is_service_available() {
    raise unavailable_service_error()
  }
  let eff_schema = resolve_schema(schema, schema_name, attributes)
  let sh = eff_schema.as_boxed()
  let (keys, vals) = split_attributes(attributes)
  let cancel_h = @LinuxRuntime.gobject_or_none(
    cancellable.map(fn(c) { @LinuxRuntime.IsGObject::as_gobject(c) }),
  )
  let ok = c_secret_password_store_attrs_sync(
    sh,
    keys,
    vals,
    collection,
    label,
    password,
    cancel_h,
  )
  @LinuxRuntime.keep_alive_boxed(sh)
  @LinuxRuntime.keep_alive_strv(keys)
  @LinuxRuntime.keep_alive_strv(vals)
  @LinuxRuntime.keep_alive_string(collection)
  @LinuxRuntime.keep_alive_string(label)
  @LinuxRuntime.keep_alive_string(password)
  @LinuxRuntime.keep_alive_gobject(cancel_h)
  @LinuxRuntime.check_gerror()
  ok
}

///|
/// Look up a password in the Secret Service (`None` when absent), raising
/// `GError` immediately if no D-Bus Secret Service is running.
pub fn try_password_lookup(
  attributes : ArrayView[(String, String)],
  schema? : Schema,
  schema_name? : String = "org.opraying.linux.secret",
  cancellable? : &@Gio.IsCancellable,
) -> String? raise @LinuxRuntime.GError {
  if !is_service_available() {
    raise unavailable_service_error()
  }
  let eff_schema = resolve_schema(schema, schema_name, attributes)
  let sh = eff_schema.as_boxed()
  let (keys, vals) = split_attributes(attributes)
  let cancel_h = @LinuxRuntime.gobject_or_none(
    cancellable.map(fn(c) { @LinuxRuntime.IsGObject::as_gobject(c) }),
  )
  let raw = c_secret_password_lookup_attrs_sync(sh, keys, vals, cancel_h)
  @LinuxRuntime.keep_alive_boxed(sh)
  @LinuxRuntime.keep_alive_strv(keys)
  @LinuxRuntime.keep_alive_strv(vals)
  @LinuxRuntime.keep_alive_gobject(cancel_h)
  @LinuxRuntime.check_gerror()
  @LinuxRuntime.string_or_none(raw)
}

///|
/// Remove matching passwords from the Secret Service, raising `GError`
/// immediately if no D-Bus Secret Service is running.
pub fn try_password_clear(
  attributes : ArrayView[(String, String)],
  schema? : Schema,
  schema_name? : String = "org.opraying.linux.secret",
  cancellable? : &@Gio.IsCancellable,
) -> Bool raise @LinuxRuntime.GError {
  if !is_service_available() {
    raise unavailable_service_error()
  }
  let eff_schema = resolve_schema(schema, schema_name, attributes)
  let sh = eff_schema.as_boxed()
  let (keys, vals) = split_attributes(attributes)
  let cancel_h = @LinuxRuntime.gobject_or_none(
    cancellable.map(fn(c) { @LinuxRuntime.IsGObject::as_gobject(c) }),
  )
  let ok = c_secret_password_clear_attrs_sync(sh, keys, vals, cancel_h)
  @LinuxRuntime.keep_alive_boxed(sh)
  @LinuxRuntime.keep_alive_strv(keys)
  @LinuxRuntime.keep_alive_strv(vals)
  @LinuxRuntime.keep_alive_gobject(cancel_h)
  @LinuxRuntime.check_gerror()
  ok
}

///|
/// Build a `Secret.Schema` with the standard `("service", "account")` string attributes.
pub fn Schema::for_service_account(
  name : String,
  flags? : SchemaFlags = SchemaFlags::none(),
) -> Schema {
  Schema::for_attributes(name, ["service", "account"], flags~)
}

///|
/// Build a `Secret.Schema` with `("protocol", "server", "user")` string attributes.
pub fn Schema::for_host_user(
  name : String,
  flags? : SchemaFlags = SchemaFlags::none(),
) -> Schema {
  Schema::for_attributes(name, ["protocol", "server", "user"], flags~)
}

///|
/// Build a `Secret.Schema` with `SchemaFlags::dont_match_name()` enabled.
pub fn Schema::with_dont_match_name(
  name : String,
  attribute_names : ArrayView[String],
) -> Schema {
  Schema::for_attributes(
    name,
    attribute_names,
    flags=SchemaFlags::dont_match_name(),
  )
}

///|
/// Return the canonical lowercase label for a `SchemaAttributeType`.
pub fn SchemaAttributeType::label(self : SchemaAttributeType) -> String {
  match self {
    GString => "string"
    Integer => "integer"
    Boolean => "boolean"
    Unknown(_) => "unknown"
  }
}

///|
/// Return `true` when `self` is `SchemaAttributeType::GString`.
pub fn SchemaAttributeType::is_string(self : SchemaAttributeType) -> Bool {
  self is GString
}

///|
/// Return `true` when `self` is `SchemaAttributeType::Integer`.
pub fn SchemaAttributeType::is_integer(self : SchemaAttributeType) -> Bool {
  self is Integer
}

///|
/// Return `true` when `self` is `SchemaAttributeType::Boolean`.
pub fn SchemaAttributeType::is_boolean(self : SchemaAttributeType) -> Bool {
  self is Boolean
}

///|
/// Create a `Secret.Value` from a UTF-8 `secret` string (default `content_type="text/plain"`).
pub fn Value::from_text(
  secret : String,
  content_type? : String = "text/plain",
) -> Value {
  Value::new(secret, -1L, content_type)
}

///|
/// Return the secret text of `self`, or `""` if the value is binary/non-text.
pub fn Value::text_or_empty(self : Value) -> String {
  self.text().unwrap_or("")
}

///|
/// Store a `(service, account)` password in the Secret Service, raising `GError`
/// immediately if no D-Bus Secret Service is running.
pub fn try_password_store_account(
  service : String,
  account : String,
  password : String,
  label? : String,
  schema_name? : String = "org.opraying.linux.secret",
  collection? : String = COLLECTION_DEFAULT,
  cancellable? : &@Gio.IsCancellable,
) -> Bool raise @LinuxRuntime.GError {
  let eff_label = label.unwrap_or("\{service} (\{account})")
  try_password_store(
    [("service", service), ("account", account)],
    eff_label,
    password,
    schema_name~,
    collection~,
    cancellable?,
  )
}

///|
/// Look up a `(service, account)` password in the Secret Service (`None` when absent),
/// raising `GError` immediately if no D-Bus Secret Service is running.
pub fn try_password_lookup_account(
  service : String,
  account : String,
  schema_name? : String = "org.opraying.linux.secret",
  cancellable? : &@Gio.IsCancellable,
) -> String? raise @LinuxRuntime.GError {
  try_password_lookup(
    [("service", service), ("account", account)],
    schema_name~,
    cancellable?,
  )
}

///|
/// Clear a `(service, account)` password from the Secret Service, raising `GError`
/// immediately if no D-Bus Secret Service is running.
pub fn try_password_clear_account(
  service : String,
  account : String,
  schema_name? : String = "org.opraying.linux.secret",
  cancellable? : &@Gio.IsCancellable,
) -> Bool raise @LinuxRuntime.GError {
  try_password_clear(
    [("service", service), ("account", account)],
    schema_name~,
    cancellable?,
  )
}

///|
/// Store a transient password in `COLLECTION_SESSION` (`"session"`), raising
/// `GError` immediately if no D-Bus Secret Service is running.
pub fn try_password_store_session(
  attributes : ArrayView[(String, String)],
  label : String,
  password : String,
  schema? : Schema,
  schema_name? : String = "org.opraying.linux.secret",
  cancellable? : &@Gio.IsCancellable,
) -> Bool raise @LinuxRuntime.GError {
  try_password_store(
    attributes,
    label,
    password,
    schema?,
    schema_name~,
    collection=COLLECTION_SESSION,
    cancellable?,
  )
}

///|
/// Connect to the default `Secret.Service` synchronously, raising `GError`
/// immediately if no D-Bus Secret Service is running.
pub fn try_service_get(
  flags? : ServiceFlags = ServiceFlags::none(),
  cancellable? : &@Gio.IsCancellable,
) -> Service raise @LinuxRuntime.GError {
  if !is_service_available() {
    raise unavailable_service_error()
  }
  Service::get_sync(flags, cancellable?)
}
