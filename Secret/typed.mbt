///|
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
  attributes : Array[(String, String)],
) -> (FixedArray[String], FixedArray[String]) {
  let keys : Array[String] = Array(capacity=attributes.length())
  let vals : Array[String] = Array(capacity=attributes.length())
  for pair in attributes {
    keys.push(pair.0)
    vals.push(pair.1)
  }
  (FixedArray::from_array(keys), FixedArray::from_array(vals))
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
  attribute_names : Array[String],
  flags? : SchemaFlags = SchemaFlags::none(),
) -> Schema {
  let attrs = FixedArray::from_array(attribute_names)
  let raw = c_secret_schema_for_attributes(name, flags.raw, attrs)
  @LinuxRuntime.keep_alive_string(name)
  @LinuxRuntime.keep_alive_strv(attrs)
  Schema::from_boxed(@LinuxRuntime.adopt_boxed(raw).unwrap())
}

///|
fn resolve_schema(
  schema : Schema?,
  schema_name : String,
  attributes : Array[(String, String)],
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
  attributes : Array[(String, String)],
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
  attributes : Array[(String, String)],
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
  attributes : Array[(String, String)],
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
