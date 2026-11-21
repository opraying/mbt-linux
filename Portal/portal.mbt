///|
/// Pure MoonBit async client for XDG Desktop Portals (`org.freedesktop.portal.Desktop`)
/// built over `@Gio.DBusConnection::call_method_async` and `@GLib.Variant` containers.

///|
pub let desktop_portal_bus : String = "org.freedesktop.portal.Desktop"

///|
pub let desktop_portal_path : String = "/org/freedesktop/portal/desktop"

///|
/// System appearance preference reported by `org.freedesktop.portal.Settings`.
pub(all) enum ColorScheme {
  NoPreference
  PreferDark
  PreferLight
}

///|
pub fn ColorScheme::from_portal_uint(v : UInt) -> ColorScheme {
  match v {
    1U => PreferDark
    2U => PreferLight
    _ => NoPreference
  }
}

///|
pub fn ColorScheme::to_portal_uint(self : ColorScheme) -> UInt {
  match self {
    NoPreference => 0U
    PreferDark => 1U
    PreferLight => 2U
  }
}

///|
pub impl Eq for ColorScheme with equal(self, other) {
  self.to_portal_uint() == other.to_portal_uint()
}

///|
pub extend ColorScheme with Eq::{equal, not_equal}

///|
pub impl Show for ColorScheme with output(self, logger) {
  let s = match self {
    NoPreference => "ColorScheme::NoPreference"
    PreferDark => "ColorScheme::PreferDark"
    PreferLight => "ColorScheme::PreferLight"
  }
  logger.write_string(s)
}

///|
pub extend ColorScheme with Show::{output, to_string}

///|
pub impl @debug.Debug for ColorScheme with to_repr(self) {
  @debug.Repr::literal(self.to_string())
}

///|
pub extend ColorScheme with @debug.Debug::{to_repr}

///|
/// Async session-bus client targeting `org.freedesktop.portal.Desktop`.
pub struct PortalClient {
  priv conn : @Gio.DBusConnection
}

///|
/// Wrap an existing `Gio.DBusConnection` as a `PortalClient`.
pub fn PortalClient::from_connection(conn : @Gio.DBusConnection) -> PortalClient {
  { conn, }
}

///|
/// Borrow the underlying `Gio.DBusConnection`.
pub fn PortalClient::connection(self : PortalClient) -> @Gio.DBusConnection {
  self.conn
}

///|
/// Connect asynchronously to the user session bus for XDG Desktop Portal calls.
pub async fn PortalClient::connect_session_async(
  cancellable? : &@Gio.IsCancellable,
) -> PortalClient raise @GtkRuntime.GError {
  let conn = @Gio.bus_get_async(@Gio.BusType::Session, cancellable?)
  { conn, }
}

///|
fn extract_string_or_objpath(v : @GLib.Variant) -> String? {
  let ty = v.get_type_string()
  if ty == "s" || ty == "o" || ty == "g" {
    Some(@GtkRuntime.gvariant_get_string(v.as_boxed()))
  } else {
    None
  }
}

///|
/// Unwrap a Settings `Read` / `ReadOne` reply (`(v)` or nested `v` -> `u`) into `ColorScheme`.
pub fn decode_settings_color_scheme(reply : @GLib.Variant) -> ColorScheme {
  let mut cur = reply
  while cur.get_type_string() == "(v)" || cur.get_type_string() == "v" {
    if cur.get_type_string() == "(v)" {
      if cur.n_children() == 0UL {
        return NoPreference
      }
      cur = cur.get_child_value(0UL).get_variant()
    } else {
      cur = cur.get_variant()
    }
  }
  if cur.get_type_string() == "u" {
    ColorScheme::from_portal_uint(cur.get_uint32())
  } else {
    NoPreference
  }
}

///|
/// Build the `(sa{sv})` `GVariant` payload for `org.freedesktop.portal.Notification.AddNotification`.
pub fn build_notification_variant(
  id : String,
  title : String,
  body? : String,
  priority? : String,
) -> @GLib.Variant {
  let entries : Array[(String, @GLib.Variant)] = [
    ("title", @GLib.Variant::from_string(title)),
  ]
  match body {
    Some(b) => entries.push(("body", @GLib.Variant::from_string(b)))
    None => ()
  }
  match priority {
    Some(p) => entries.push(("priority", @GLib.Variant::from_string(p)))
    None => ()
  }
  @GLib.Variant::from_tuple([
    @GLib.Variant::from_string(id),
    @GLib.Variant::from_dict(entries),
  ])
}

///|
/// Build options dictionary (`a{sv}`) for `org.freedesktop.portal.OpenURI.OpenURI`.
pub fn build_open_uri_options(writable? : Bool = false) -> @GLib.Variant {
  let entries : Array[(String, @GLib.Variant)] = []
  if writable {
    entries.push(("writable", @GLib.Variant::from_bool(true)))
  }
  @GLib.Variant::from_dict(entries)
}

///|
/// Build options dictionary (`a{sv}`) for `org.freedesktop.portal.FileChooser.OpenFile`.
pub fn build_open_file_options(
  multiple? : Bool = false,
  directory? : Bool = false,
  accept_label? : String,
) -> @GLib.Variant {
  let entries : Array[(String, @GLib.Variant)] = []
  if multiple {
    entries.push(("multiple", @GLib.Variant::from_bool(true)))
  }
  if directory {
    entries.push(("directory", @GLib.Variant::from_bool(true)))
  }
  match accept_label {
    Some(lbl) => entries.push(("accept_label", @GLib.Variant::from_string(lbl)))
    None => ()
  }
  @GLib.Variant::from_dict(entries)
}

///|
/// Decode an `(o)` object-path reply from a portal method returning a request handle.
pub fn decode_request_handle(reply : @GLib.Variant) -> String? {
  if reply.get_type_string() == "(o)" && reply.n_children() >= 1UL {
    extract_string_or_objpath(reply.get_child_value(0UL))
  } else {
    extract_string_or_objpath(reply)
  }
}

///|
/// Read an arbitrary desktop setting (`org.freedesktop.portal.Settings.Read`).
pub async fn PortalClient::read_setting_async(
  self : PortalClient,
  namespace_ : String,
  key : String,
  cancellable? : &@Gio.IsCancellable,
) -> @GLib.Variant raise @GtkRuntime.GError {
  let params = @GLib.Variant::from_tuple([
    @GLib.Variant::from_string(namespace_),
    @GLib.Variant::from_string(key),
  ])
  let reply = self.conn.call_method_async(
    Some(desktop_portal_bus),
    desktop_portal_path,
    "org.freedesktop.portal.Settings",
    "Read",
    parameters=params,
    reply_type=@GLib.VariantType::new("(v)"),
    cancellable?,
  )
  if reply.n_children() >= 1UL {
    reply.get_child_value(0UL).get_variant()
  } else {
    reply
  }
}

///|
/// Read the desktop dark/light appearance preference (`org.freedesktop.appearance` / `color-scheme`).
pub async fn PortalClient::read_color_scheme_async(
  self : PortalClient,
  cancellable? : &@Gio.IsCancellable,
) -> ColorScheme raise @GtkRuntime.GError {
  let v = self.read_setting_async(
    "org.freedesktop.appearance",
    "color-scheme",
    cancellable?,
  )
  decode_settings_color_scheme(v)
}

///|
/// Send a desktop notification (`org.freedesktop.portal.Notification.AddNotification`).
pub async fn PortalClient::add_notification_async(
  self : PortalClient,
  id : String,
  title : String,
  body? : String,
  priority? : String,
  cancellable? : &@Gio.IsCancellable,
) -> Unit raise @GtkRuntime.GError {
  let params = build_notification_variant(id, title, body?, priority?)
  ignore(
    self.conn.call_method_async(
      Some(desktop_portal_bus),
      desktop_portal_path,
      "org.freedesktop.portal.Notification",
      "AddNotification",
      parameters=params,
      cancellable?,
    ),
  )
}

///|
/// Withdraw a previously posted notification (`org.freedesktop.portal.Notification.RemoveNotification`).
pub async fn PortalClient::remove_notification_async(
  self : PortalClient,
  id : String,
  cancellable? : &@Gio.IsCancellable,
) -> Unit raise @GtkRuntime.GError {
  let params = @GLib.Variant::from_tuple([@GLib.Variant::from_string(id)])
  ignore(
    self.conn.call_method_async(
      Some(desktop_portal_bus),
      desktop_portal_path,
      "org.freedesktop.portal.Notification",
      "RemoveNotification",
      parameters=params,
      cancellable?,
    ),
  )
}

///|
/// Open an external URI via the system portal (`org.freedesktop.portal.OpenURI.OpenURI`),
/// returning the portal Request object path.
pub async fn PortalClient::open_uri_async(
  self : PortalClient,
  uri : String,
  parent_window? : String = "",
  writable? : Bool = false,
  cancellable? : &@Gio.IsCancellable,
) -> String raise @GtkRuntime.GError {
  let params = @GLib.Variant::from_tuple([
    @GLib.Variant::from_string(parent_window),
    @GLib.Variant::from_string(uri),
    build_open_uri_options(writable~),
  ])
  let reply = self.conn.call_method_async(
    Some(desktop_portal_bus),
    desktop_portal_path,
    "org.freedesktop.portal.OpenURI",
    "OpenURI",
    parameters=params,
    reply_type=@GLib.VariantType::new("(o)"),
    cancellable?,
  )
  decode_request_handle(reply).unwrap_or("")
}

///|
/// Request an interactive file open dialog via `org.freedesktop.portal.FileChooser.OpenFile`,
/// returning the portal Request object path.
pub async fn PortalClient::open_file_request_async(
  self : PortalClient,
  title : String,
  parent_window? : String = "",
  multiple? : Bool = false,
  directory? : Bool = false,
  accept_label? : String,
  cancellable? : &@Gio.IsCancellable,
) -> String raise @GtkRuntime.GError {
  let params = @GLib.Variant::from_tuple([
    @GLib.Variant::from_string(parent_window),
    @GLib.Variant::from_string(title),
    build_open_file_options(multiple~, directory~, accept_label?),
  ])
  let reply = self.conn.call_method_async(
    Some(desktop_portal_bus),
    desktop_portal_path,
    "org.freedesktop.portal.FileChooser",
    "OpenFile",
    parameters=params,
    reply_type=@GLib.VariantType::new("(o)"),
    cancellable?,
  )
  decode_request_handle(reply).unwrap_or("")
}
