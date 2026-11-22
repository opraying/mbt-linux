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
) -> PortalClient raise @LinuxRuntime.GError {
  let conn = @Gio.bus_get_async(@Gio.BusType::Session, cancellable?)
  { conn, }
}

///|
fn extract_string_or_objpath(v : @GLib.Variant) -> String? {
  let ty = v.get_type_string()
  if ty == "s" || ty == "o" || ty == "g" {
    Some(@LinuxRuntime.gvariant_get_string(v.as_boxed()))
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
  let entries : Array[(String, &@GLib.ToVariant)] = [("title", title)]
  match body {
    Some(b) => entries.push(("body", b))
    None => ()
  }
  match priority {
    Some(p) => entries.push(("priority", p))
    None => ()
  }
  @GLib.Variant::tuple_of([id, @GLib.Variant::dict_of(entries)])
}

///|
/// Build options dictionary (`a{sv}`) for `org.freedesktop.portal.OpenURI.OpenURI`.
pub fn build_open_uri_options(
  writable? : Bool = false,
  handle_token? : String,
) -> @GLib.Variant {
  let entries : Array[(String, &@GLib.ToVariant)] = []
  if writable {
    entries.push(("writable", true))
  }
  match handle_token {
    Some(tok) => entries.push(("handle_token", tok))
    None => ()
  }
  @GLib.Variant::dict_of(entries)
}

///|
/// Build options dictionary (`a{sv}`) for `org.freedesktop.portal.FileChooser.OpenFile`.
pub fn build_open_file_options(
  multiple? : Bool = false,
  directory? : Bool = false,
  accept_label? : String,
  handle_token? : String,
) -> @GLib.Variant {
  let entries : Array[(String, &@GLib.ToVariant)] = []
  if multiple {
    entries.push(("multiple", true))
  }
  if directory {
    entries.push(("directory", true))
  }
  match accept_label {
    Some(lbl) => entries.push(("accept_label", lbl))
    None => ()
  }
  match handle_token {
    Some(tok) => entries.push(("handle_token", tok))
    None => ()
  }
  @GLib.Variant::dict_of(entries)
}

///|
/// Build options dictionary (`a{sv}`) for `org.freedesktop.portal.FileChooser.SaveFile`.
pub fn build_save_file_options(
  current_name? : String,
  current_folder? : String,
  accept_label? : String,
  handle_token? : String,
) -> @GLib.Variant {
  let entries : Array[(String, &@GLib.ToVariant)] = []
  match current_name {
    Some(name) => entries.push(("current_name", name))
    None => ()
  }
  match current_folder {
    Some(folder) => {
      let folder_bytes = @GLib.Variant::new_from_bytes(
        @GLib.VariantType::new("ay"),
        @GLib.GBytes::from_bytes(@LinuxRuntime.utf8_cstr(folder)),
        true,
      )
      entries.push(("current_folder", folder_bytes))
    }
    None => ()
  }
  match accept_label {
    Some(lbl) => entries.push(("accept_label", lbl))
    None => ()
  }
  match handle_token {
    Some(tok) => entries.push(("handle_token", tok))
    None => ()
  }
  @GLib.Variant::dict_of(entries)
}

///|
/// Compute the expected XDG Desktop Portal `Request` object path from the
/// connection's unique D-Bus name and `handle_token`.
pub fn portal_request_path(sender_unique_name : String, token : String) -> String {
  let stripped = if sender_unique_name.has_prefix(":") {
    let buf = StringBuilder()
    let mut first = true
    for ch in sender_unique_name {
      if first {
        first = false
      } else {
        buf.write_char(ch)
      }
    }
    buf.to_string()
  } else {
    sender_unique_name
  }
  let sanitized = stripped.replace(old=".", new="_")
  "/org/freedesktop/portal/desktop/request/\{sanitized}/\{token}"
}

///|
/// Decode an `org.freedesktop.portal.Request::Response` `(ua{sv})` payload into
/// `(response_code, results_map)`.
pub fn decode_portal_response(
  params : @GLib.Variant,
) -> (UInt, Map[String, @GLib.Variant])? {
  if params.get_type_string() != "(ua{sv})" || params.n_children() < 2UL {
    return None
  }
  let code_v = params.get_child_value(0UL)
  if code_v.get_type_string() != "u" {
    return None
  }
  match params.get_child_value(1UL).as_dict() {
    Some(results) => Some((code_v.get_uint32(), results))
    None => None
  }
}

///|
let portal_token_seq : Ref[Int] = { val: 0 }

///|
fn next_portal_token() -> String {
  portal_token_seq.val += 1
  "mbt_portal_req_\{portal_token_seq.val}"
}

///|
fn predicted_request_path(conn : @Gio.DBusConnection, token : String) -> String {
  match conn.get_unique_name() {
    Some(unique) => portal_request_path(unique, token)
    None => "/org/freedesktop/portal/desktop/request/0/\{token}"
  }
}

///|
/// Subscribe to `org.freedesktop.portal.Request::Response` on `request_path`
/// before invoking `trigger`, then await the response `(code, results)`.
pub async fn PortalClient::await_request_response_async(
  self : PortalClient,
  request_path : String,
  trigger : async () -> Unit raise @LinuxRuntime.GError,
  sender? : String = desktop_portal_bus,
) -> (UInt, Map[String, @GLib.Variant]) raise @LinuxRuntime.GError {
  let cond = @LinuxRuntime.AsyncCond::new()
  let result : Ref[(UInt, Map[String, @GLib.Variant])?] = { val: None }
  let sub_sender : String? = if sender.is_empty() { None } else { Some(sender) }
  let sub_id = self.conn.signal_subscribe(
    sub_sender,
    Some("org.freedesktop.portal.Request"),
    Some("Response"),
    Some(request_path),
    None,
    @Gio.DBusSignalFlags::empty(),
    fn(_conn, _sender_name, _obj_path, _iface, _signal_name, params) {
      match decode_portal_response(params) {
        Some(pair) => {
          result.val = Some(pair)
          cond.broadcast()
        }
        None => ()
      }
    },
  )
  defer self.conn.signal_unsubscribe(sub_id)
  trigger()
  while result.val is None {
    cond.wait()
  }
  result.val.unwrap()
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
) -> @GLib.Variant raise @LinuxRuntime.GError {
  let params = @GLib.Variant::tuple_of([namespace_, key])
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
) -> ColorScheme raise @LinuxRuntime.GError {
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
) -> Unit raise @LinuxRuntime.GError {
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
) -> Unit raise @LinuxRuntime.GError {
  let params = @GLib.Variant::tuple_of([id])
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
) -> String raise @LinuxRuntime.GError {
  let params = @GLib.Variant::tuple_of([
    parent_window,
    uri,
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
) -> String raise @LinuxRuntime.GError {
  let params = @GLib.Variant::tuple_of([
    parent_window,
    title,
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

///|
fn extract_response_uris(results : Map[String, @GLib.Variant]) -> Array[String] {
  match results.get("uris") {
    Some(v) => v.as_strv().unwrap_or([])
    None => []
  }
}

///|
/// Open an interactive file open dialog via `org.freedesktop.portal.FileChooser.OpenFile`
/// and await the `Request::Response` signal. Returns `Some(uris)` on acceptance
/// (`code == 0`) or `None` if cancelled/declined.
pub async fn PortalClient::open_file_async(
  self : PortalClient,
  title : String,
  parent_window? : String = "",
  multiple? : Bool = false,
  directory? : Bool = false,
  accept_label? : String,
  cancellable? : &@Gio.IsCancellable,
) -> Array[String]? raise @LinuxRuntime.GError {
  let token = next_portal_token()
  let request_path = predicted_request_path(self.conn, token)
  let (code, results) = self.await_request_response_async(
    request_path,
    async fn() raise @LinuxRuntime.GError {
      let params = @GLib.Variant::tuple_of([
        parent_window,
        title,
        build_open_file_options(
          multiple~,
          directory~,
          accept_label?,
          handle_token=token,
        ),
      ])
      ignore(
        self.conn.call_method_async(
          Some(desktop_portal_bus),
          desktop_portal_path,
          "org.freedesktop.portal.FileChooser",
          "OpenFile",
          parameters=params,
          reply_type=@GLib.VariantType::new("(o)"),
          cancellable?,
        ),
      )
    },
  )
  if code == 0U {
    Some(extract_response_uris(results))
  } else {
    None
  }
}

///|
/// Open an interactive file save dialog via `org.freedesktop.portal.FileChooser.SaveFile`
/// and await the `Request::Response` signal. Returns `Some(uri)` on acceptance
/// (`code == 0`) or `None` if cancelled/declined.
pub async fn PortalClient::save_file_async(
  self : PortalClient,
  title : String,
  parent_window? : String = "",
  current_name? : String,
  current_folder? : String,
  accept_label? : String,
  cancellable? : &@Gio.IsCancellable,
) -> String? raise @LinuxRuntime.GError {
  let token = next_portal_token()
  let request_path = predicted_request_path(self.conn, token)
  let (code, results) = self.await_request_response_async(
    request_path,
    async fn() raise @LinuxRuntime.GError {
      let params = @GLib.Variant::tuple_of([
        parent_window,
        title,
        build_save_file_options(
          current_name?,
          current_folder?,
          accept_label?,
          handle_token=token,
        ),
      ])
      ignore(
        self.conn.call_method_async(
          Some(desktop_portal_bus),
          desktop_portal_path,
          "org.freedesktop.portal.FileChooser",
          "SaveFile",
          parameters=params,
          reply_type=@GLib.VariantType::new("(o)"),
          cancellable?,
        ),
      )
    },
  )
  if code == 0U {
    let uris = extract_response_uris(results)
    if uris.is_empty() {
      None
    } else {
      Some(uris[0])
    }
  } else {
    None
  }
}
