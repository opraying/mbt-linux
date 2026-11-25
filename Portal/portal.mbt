///|
/// - **Overlay**: raii-async
///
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
  let ty = v.type_string()
  if ty == "s" || ty == "o" || ty == "g" {
    Some(@LinuxRuntime.gvariant_get_string(v.as_boxed()))
  } else {
    None
  }
}

///|
fn unwrap_variant(v : @GLib.Variant) -> @GLib.Variant {
  let mut cur = v
  while cur.type_string() == "(v)" || cur.type_string() == "v" {
    if cur.type_string() == "(v)" {
      if cur.n_children() == 0UL {
        return cur
      }
      cur = cur.get_child_value(0UL).variant()
    } else {
      cur = cur.variant()
    }
  }
  cur
}

///|
/// Unwrap a Settings `Read` / `ReadOne` reply (`(v)` or nested `v` -> `u`) into `ColorScheme`.
pub fn decode_settings_color_scheme(reply : @GLib.Variant) -> ColorScheme {
  let cur = unwrap_variant(reply)
  if cur.type_string() == "u" {
    ColorScheme::from_portal_uint(cur.uint32())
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
        @LinuxRuntime.utf8_cstr(folder),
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
  if params.type_string() != "(ua{sv})" || params.n_children() < 2UL {
    return None
  }
  let code_v = params.get_child_value(0UL)
  if code_v.type_string() != "u" {
    return None
  }
  match params.get_child_value(1UL).as_dict() {
    Some(results) => Some((code_v.uint32(), results))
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
  match conn.unique_name() {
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
  if reply.type_string() == "(o)" && reply.n_children() >= 1UL {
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
    reply.get_child_value(0UL).variant()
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

///|
fn dbus_signal_subscription(
  conn : @Gio.DBusConnection,
  sub_id : UInt,
) -> @LinuxRuntime.Subscription {
  let weak = @LinuxRuntime.WeakRef::new(@LinuxRuntime.IsGObject::as_gobject(conn))
  let active : Ref[Bool] = { val: sub_id != 0U }
  @LinuxRuntime.Subscription::new(
    fn() {
      if active.val {
        active.val = false
        match weak.get() {
          Some(h) =>
            @Gio.DBusConnection::from_gobject(h).signal_unsubscribe(sub_id)
          None => ()
        }
      }
    },
    is_active=fn() { active.val && weak.get() is Some(_) },
  )
}

///|
fn portal_error(code : UInt, msg : String) -> @LinuxRuntime.GError {
  @LinuxRuntime.GError::new("portal-error", code.reinterpret_as_int(), msg)
}

///|
/// Read a desktop setting via `org.freedesktop.portal.Settings.Read`,
/// unwrapping nested `v` containers. Returns `None` if the setting is not found.
pub async fn PortalClient::read_value(
  self : PortalClient,
  namespace_ : String,
  key : String,
  cancellable? : &@Gio.IsCancellable,
) -> @GLib.Variant? raise @LinuxRuntime.GError {
  let res : Result[@GLib.Variant, @LinuxRuntime.GError] = try {
    Ok(self.read_setting_async(namespace_, key, cancellable?))
  } catch {
    err => Err(err)
  }
  match res {
    Ok(v) => Some(unwrap_variant(v))
    Err(err) => {
      let msg = err.message()
      if msg.contains("NotFound") || msg.contains("Requested setting not found") {
        None
      } else {
        raise err
      }
    }
  }
}

///|
/// Read a string setting via `org.freedesktop.portal.Settings.Read`.
pub async fn PortalClient::read_string(
  self : PortalClient,
  namespace_ : String,
  key : String,
  cancellable? : &@Gio.IsCancellable,
) -> String? raise @LinuxRuntime.GError {
  match self.read_value(namespace_, key, cancellable?) {
    Some(v) => v.as_string()
    None => None
  }
}

///|
/// Read an unsigned 32-bit integer setting via `org.freedesktop.portal.Settings.Read`.
pub async fn PortalClient::read_uint(
  self : PortalClient,
  namespace_ : String,
  key : String,
  cancellable? : &@Gio.IsCancellable,
) -> UInt? raise @LinuxRuntime.GError {
  match self.read_value(namespace_, key, cancellable?) {
    Some(v) => v.as_uint32()
    None => None
  }
}

///|
/// Decode an `org.freedesktop.portal.Settings::SettingChanged` `(ssv)` payload.
pub fn decode_setting_changed(
  params : @GLib.Variant,
) -> (String, String, @GLib.Variant)? {
  if params.type_string() != "(ssv)" || params.n_children() < 3UL {
    return None
  }
  match
    (
      params.get_child_value(0UL).as_string(),
      params.get_child_value(1UL).as_string(),
    ) {
    (Some(ns), Some(key)) =>
      Some((ns, key, unwrap_variant(params.get_child_value(2UL).variant())))
    _ => None
  }
}

///|
/// Subscribe to `org.freedesktop.portal.Settings::SettingChanged` on `conn`.
pub fn connect_setting_changed(
  conn : @Gio.DBusConnection,
  f : (String, String, @GLib.Variant) -> Unit,
  sender? : String = desktop_portal_bus,
) -> @LinuxRuntime.Subscription {
  let sub_sender : String? = if sender.is_empty() { None } else { Some(sender) }
  let sub_id = conn.signal_subscribe(
    sub_sender,
    Some("org.freedesktop.portal.Settings"),
    Some("SettingChanged"),
    Some(desktop_portal_path),
    None,
    @Gio.DBusSignalFlags::empty(),
    fn(_conn, _sender_name, _obj_path, _iface, _signal_name, params) {
      match decode_setting_changed(params) {
        Some((ns, key, val)) => f(ns, key, val)
        None => ()
      }
    },
  )
  dbus_signal_subscription(conn, sub_id)
}

///|
/// Subscribe to `org.freedesktop.portal.Settings::SettingChanged` on `self`.
pub fn PortalClient::connect_setting_changed(
  self : PortalClient,
  f : (String, String, @GLib.Variant) -> Unit,
  sender? : String = desktop_portal_bus,
) -> @LinuxRuntime.Subscription {
  connect_setting_changed(self.conn, f, sender~)
}

///|
/// Build options dictionary (`a{sv}`) for `org.freedesktop.portal.Screenshot.Screenshot`.
pub fn build_screenshot_options(
  interactive? : Bool = false,
  modal? : Bool = true,
  handle_token? : String,
) -> @GLib.Variant {
  let entries : Array[(String, &@GLib.ToVariant)] = [
    ("interactive", interactive),
    ("modal", modal),
  ]
  match handle_token {
    Some(tok) => entries.push(("handle_token", tok))
    None => ()
  }
  @GLib.Variant::dict_of(entries)
}

///|
/// Extract `"uri"` from a `Screenshot` portal response results map.
pub fn extract_screenshot_uri(results : Map[String, @GLib.Variant]) -> String? {
  match results.get("uri") {
    Some(v) => v.as_string()
    None => None
  }
}

///|
/// Capture a screenshot via `org.freedesktop.portal.Screenshot.Screenshot` and
/// return the resulting file URI.
pub async fn PortalClient::take_screenshot(
  self : PortalClient,
  parent_window? : String = "",
  interactive? : Bool = false,
  modal? : Bool = true,
  cancellable? : &@Gio.IsCancellable,
) -> String raise @LinuxRuntime.GError {
  let token = next_portal_token()
  let request_path = predicted_request_path(self.conn, token)
  let (code, results) = self.await_request_response_async(
    request_path,
    async fn() raise @LinuxRuntime.GError {
      let params = @GLib.Variant::tuple_of([
        parent_window,
        build_screenshot_options(
          interactive~,
          modal~,
          handle_token=token,
        ),
      ])
      ignore(
        self.conn.call_method_async(
          Some(desktop_portal_bus),
          desktop_portal_path,
          "org.freedesktop.portal.Screenshot",
          "Screenshot",
          parameters=params,
          reply_type=@GLib.VariantType::new("(o)"),
          cancellable?,
        ),
      )
    },
  )
  if code != 0U {
    raise portal_error(code, "Screenshot portal failed with response \{code}")
  }
  match extract_screenshot_uri(results) {
    Some(uri) => uri
    None => raise portal_error(2U, "Screenshot portal response missing 'uri'")
  }
}

///|
/// `org.freedesktop.portal.Inhibit` flags: Logout (`1`), UserSwitch (`2`), Suspend (`4`), Idle (`8`).
pub let inhibit_logout : UInt = 1U

///|
pub let inhibit_user_switch : UInt = 2U

///|
pub let inhibit_suspend : UInt = 4U

///|
pub let inhibit_idle : UInt = 8U

///|
/// Build options dictionary (`a{sv}`) for `org.freedesktop.portal.Inhibit.Inhibit`.
pub fn build_inhibit_options(
  reason? : String,
  handle_token? : String,
) -> @GLib.Variant {
  let entries : Array[(String, &@GLib.ToVariant)] = []
  match reason {
    Some(r) => entries.push(("reason", r))
    None => ()
  }
  match handle_token {
    Some(tok) => entries.push(("handle_token", tok))
    None => ()
  }
  @GLib.Variant::dict_of(entries)
}

///|
/// Inhibit session actions (`org.freedesktop.portal.Inhibit.Inhibit`), returning
/// the portal request handle object path to pass to `uninhibit`.
pub async fn PortalClient::inhibit(
  self : PortalClient,
  window_id : String,
  flags : UInt,
  reason : String,
  cancellable? : &@Gio.IsCancellable,
) -> String raise @LinuxRuntime.GError {
  let token = next_portal_token()
  let params = @GLib.Variant::tuple_of([
    window_id,
    flags,
    build_inhibit_options(reason~, handle_token=token),
  ])
  let reply = self.conn.call_method_async(
    Some(desktop_portal_bus),
    desktop_portal_path,
    "org.freedesktop.portal.Inhibit",
    "Inhibit",
    parameters=params,
    reply_type=@GLib.VariantType::new("(o)"),
    cancellable?,
  )
  decode_request_handle(reply).unwrap_or("")
}

///|
/// Release an inhibit handle previously returned by `inhibit` (`org.freedesktop.portal.Request.Close`).
pub async fn PortalClient::uninhibit(
  self : PortalClient,
  handle_path : String,
  cancellable? : &@Gio.IsCancellable,
) -> Unit raise @LinuxRuntime.GError {
  ignore(
    self.conn.call_method_async(
      Some(desktop_portal_bus),
      handle_path,
      "org.freedesktop.portal.Request",
      "Close",
      parameters=@GLib.Variant::tuple_of([]),
      cancellable?,
    ),
  )
}

///|
/// Build options dictionary (`a{sv}`) for `org.freedesktop.portal.Background.RequestBackground`.
pub fn build_background_options(
  reason? : String,
  autostart? : Bool = false,
  commandline? : Array[String],
  handle_token? : String,
) -> @GLib.Variant {
  let entries : Array[(String, &@GLib.ToVariant)] = [("autostart", autostart)]
  match reason {
    Some(r) => entries.push(("reason", r))
    None => ()
  }
  match commandline {
    Some(cmd) => entries.push(("commandline", cmd))
    None => ()
  }
  match handle_token {
    Some(tok) => entries.push(("handle_token", tok))
    None => ()
  }
  @GLib.Variant::dict_of(entries)
}

///|
/// Request background/autostart permission via `org.freedesktop.portal.Background.RequestBackground`.
pub async fn PortalClient::request_background(
  self : PortalClient,
  parent_window? : String = "",
  reason? : String,
  autostart? : Bool = false,
  commandline? : Array[String],
  cancellable? : &@Gio.IsCancellable,
) -> Bool raise @LinuxRuntime.GError {
  let token = next_portal_token()
  let request_path = predicted_request_path(self.conn, token)
  let (code, results) = self.await_request_response_async(
    request_path,
    async fn() raise @LinuxRuntime.GError {
      let params = @GLib.Variant::tuple_of([
        parent_window,
        build_background_options(
          reason?,
          autostart~,
          commandline?,
          handle_token=token,
        ),
      ])
      ignore(
        self.conn.call_method_async(
          Some(desktop_portal_bus),
          desktop_portal_path,
          "org.freedesktop.portal.Background",
          "RequestBackground",
          parameters=params,
          reply_type=@GLib.VariantType::new("(o)"),
          cancellable?,
        ),
      )
    },
  )
  if code != 0U {
    return false
  }
  match results.get("background") {
    Some(v) => v.as_bool().unwrap_or(true)
    None => true
  }
}

///|
/// PipeWire stream descriptor returned by `org.freedesktop.portal.ScreenCast.Start`.
pub(all) struct ScreenCastStream {
  node_id : UInt
  props : Map[String, @GLib.Variant]
}

///|
/// Build options dictionary (`a{sv}`) for `ScreenCast.CreateSession` / `GlobalShortcuts.CreateSession`.
pub fn build_session_create_options(
  handle_token? : String,
  session_handle_token? : String,
) -> @GLib.Variant {
  let entries : Array[(String, &@GLib.ToVariant)] = []
  match handle_token {
    Some(tok) => entries.push(("handle_token", tok))
    None => ()
  }
  match session_handle_token {
    Some(stok) => entries.push(("session_handle_token", stok))
    None => ()
  }
  @GLib.Variant::dict_of(entries)
}

///|
/// Build options dictionary (`a{sv}`) for `org.freedesktop.portal.ScreenCast.SelectSources`.
pub fn build_screencast_select_sources_options(
  types? : UInt = 1U,
  multiple? : Bool = false,
  cursor_mode? : UInt = 2U,
  persist_mode? : UInt = 0U,
  handle_token? : String,
) -> @GLib.Variant {
  let entries : Array[(String, &@GLib.ToVariant)] = [
    ("types", types),
    ("multiple", multiple),
    ("cursor_mode", cursor_mode),
    ("persist_mode", persist_mode),
  ]
  match handle_token {
    Some(tok) => entries.push(("handle_token", tok))
    None => ()
  }
  @GLib.Variant::dict_of(entries)
}

///|
/// Decode `"streams"` (`a(ua{sv})`) from a `ScreenCast.Start` response map.
pub fn decode_screencast_streams(
  results : Map[String, @GLib.Variant],
) -> Array[ScreenCastStream] {
  match results.get("streams") {
    Some(arr) => {
      if arr.type_string() != "a(ua{sv})" {
        return []
      }
      let n = arr.n_children().to_int()
      let out : Array[ScreenCastStream] = Array(capacity=n)
      for i in 0..<n {
        let item = arr.get_child_value(i.to_uint64())
        if item.n_children() >= 2UL {
          let node_id = item.get_child_value(0UL).as_uint32().unwrap_or(0U)
          let props = item.get_child_value(1UL).as_dict().unwrap_or(Map([]))
          out.push({ node_id, props })
        }
      }
      out
    }
    None => []
  }
}

///|
/// Extract `"session_handle"` (`s` or `o`) from a portal `CreateSession` response map.
pub fn extract_session_handle(results : Map[String, @GLib.Variant]) -> String? {
  match results.get("session_handle") {
    Some(v) => extract_string_or_objpath(v)
    None => None
  }
}

///|
/// Create a ScreenCast session (`org.freedesktop.portal.ScreenCast.CreateSession`),
/// returning the session object path.
pub async fn PortalClient::screencast_create_session(
  self : PortalClient,
  cancellable? : &@Gio.IsCancellable,
) -> String raise @LinuxRuntime.GError {
  let token = next_portal_token()
  let session_token = "mbt_sc_\{portal_token_seq.val}"
  let request_path = predicted_request_path(self.conn, token)
  let (code, results) = self.await_request_response_async(
    request_path,
    async fn() raise @LinuxRuntime.GError {
      let params = @GLib.Variant::tuple_of([
        build_session_create_options(
          handle_token=token,
          session_handle_token=session_token,
        ),
      ])
      ignore(
        self.conn.call_method_async(
          Some(desktop_portal_bus),
          desktop_portal_path,
          "org.freedesktop.portal.ScreenCast",
          "CreateSession",
          parameters=params,
          reply_type=@GLib.VariantType::new("(o)"),
          cancellable?,
        ),
      )
    },
  )
  if code != 0U {
    raise portal_error(code, "ScreenCast.CreateSession failed with \{code}")
  }
  match extract_session_handle(results) {
    Some(sh) => sh
    None => raise portal_error(2U, "ScreenCast.CreateSession missing 'session_handle'")
  }
}

///|
/// Select ScreenCast sources (`org.freedesktop.portal.ScreenCast.SelectSources`).
/// `types`: 1=Monitor, 2=Window, 4=Virtual. `cursor_mode`: 1=Hidden, 2=Embedded, 4=Metadata.
pub async fn PortalClient::screencast_select_sources(
  self : PortalClient,
  session_handle : String,
  types? : UInt = 1U,
  multiple? : Bool = false,
  cursor_mode? : UInt = 2U,
  persist_mode? : UInt = 0U,
  cancellable? : &@Gio.IsCancellable,
) -> Unit raise @LinuxRuntime.GError {
  let token = next_portal_token()
  let request_path = predicted_request_path(self.conn, token)
  let (code, _results) = self.await_request_response_async(
    request_path,
    async fn() raise @LinuxRuntime.GError {
      let params = @GLib.Variant::tuple_of([
        @GLib.Variant::new_object_path(session_handle),
        build_screencast_select_sources_options(
          types~,
          multiple~,
          cursor_mode~,
          persist_mode~,
          handle_token=token,
        ),
      ])
      ignore(
        self.conn.call_method_async(
          Some(desktop_portal_bus),
          desktop_portal_path,
          "org.freedesktop.portal.ScreenCast",
          "SelectSources",
          parameters=params,
          reply_type=@GLib.VariantType::new("(o)"),
          cancellable?,
        ),
      )
    },
  )
  if code != 0U {
    raise portal_error(code, "ScreenCast.SelectSources failed with \{code}")
  }
}

///|
/// Start a ScreenCast session (`org.freedesktop.portal.ScreenCast.Start`),
/// returning the list of PipeWire streams.
pub async fn PortalClient::screencast_start(
  self : PortalClient,
  session_handle : String,
  parent_window? : String = "",
  cancellable? : &@Gio.IsCancellable,
) -> Array[ScreenCastStream] raise @LinuxRuntime.GError {
  let token = next_portal_token()
  let request_path = predicted_request_path(self.conn, token)
  let (code, results) = self.await_request_response_async(
    request_path,
    async fn() raise @LinuxRuntime.GError {
      let opts = @GLib.Variant::dict_of([("handle_token", token)])
      let params = @GLib.Variant::tuple_of([
        @GLib.Variant::new_object_path(session_handle),
        parent_window,
        opts,
      ])
      ignore(
        self.conn.call_method_async(
          Some(desktop_portal_bus),
          desktop_portal_path,
          "org.freedesktop.portal.ScreenCast",
          "Start",
          parameters=params,
          reply_type=@GLib.VariantType::new("(o)"),
          cancellable?,
        ),
      )
    },
  )
  if code != 0U {
    raise portal_error(code, "ScreenCast.Start failed with \{code}")
  }
  decode_screencast_streams(results)
}

///|
/// Open the PipeWire remote file descriptor for `session_handle`
/// (`org.freedesktop.portal.ScreenCast.OpenPipeWireRemote` over `GUnixFDList`).
pub async fn PortalClient::screencast_open_pipewire_remote(
  self : PortalClient,
  session_handle : String,
  cancellable? : &@Gio.IsCancellable,
) -> Int raise @LinuxRuntime.GError {
  let params = @GLib.Variant::tuple_of([
    @GLib.Variant::new_object_path(session_handle),
    @GLib.Variant::dict_of([]),
  ])
  let (reply, out_fd_list) = self.conn.call_with_unix_fd_list_async(
    Some(desktop_portal_bus),
    desktop_portal_path,
    "org.freedesktop.portal.ScreenCast",
    "OpenPipeWireRemote",
    parameters=params,
    reply_type=@GLib.VariantType::new("(h)"),
    cancellable?,
  )
  let fd_idx = if reply.type_string() == "(h)" && reply.n_children() >= 1UL {
    reply.get_child_value(0UL).handle()
  } else {
    0
  }
  match out_fd_list {
    Some(list) => list.get(fd_idx)
    None =>
      raise portal_error(
        2U,
        "ScreenCast.OpenPipeWireRemote did not return a UnixFDList",
      )
  }
}

///|
/// Shortcut definition passed to `PortalClient::shortcuts_bind`.
pub(all) struct ShortcutSpec {
  id : String
  description : String
  preferred_trigger : String?
}

///|
pub fn ShortcutSpec::new(
  id : String,
  description : String,
  preferred_trigger? : String,
) -> ShortcutSpec {
  { id, description, preferred_trigger }
}

///|
/// Shortcut descriptor returned by `GlobalShortcuts.BindShortcuts` / `ListShortcuts`.
pub(all) struct BoundShortcut {
  id : String
  description : String
  trigger_description : String
}

///|
/// Build an `a(sa{sv})` GVariant array for `org.freedesktop.portal.GlobalShortcuts.BindShortcuts`.
pub fn build_shortcuts_variant(shortcuts : ArrayView[ShortcutSpec]) -> @GLib.Variant {
  let b = @GLib.VariantBuilder::new(@GLib.VariantType::new("a(sa{sv})"))
  for s in shortcuts {
    let props : Array[(String, &@GLib.ToVariant)] = [
      ("description", s.description),
    ]
    match s.preferred_trigger {
      Some(t) => props.push(("preferred_trigger", t))
      None => ()
    }
    b.add_value(@GLib.Variant::tuple_of([s.id, @GLib.Variant::dict_of(props)]))
  }
  b.end()
}

///|
/// Decode `"shortcuts"` (`a(sa{sv})`) from a `GlobalShortcuts` response map.
pub fn decode_bound_shortcuts(
  results : Map[String, @GLib.Variant],
) -> Array[BoundShortcut] {
  match results.get("shortcuts") {
    Some(arr) => {
      if arr.type_string() != "a(sa{sv})" {
        return []
      }
      let n = arr.n_children().to_int()
      let out : Array[BoundShortcut] = Array(capacity=n)
      for i in 0..<n {
        let item = arr.get_child_value(i.to_uint64())
        if item.n_children() >= 2UL {
          let id = item.get_child_value(0UL).as_string().unwrap_or("")
          let props = item.get_child_value(1UL).as_dict().unwrap_or(Map([]))
          let description = match props.get("description") {
            Some(v) => v.as_string().unwrap_or("")
            None => ""
          }
          let trigger_description = match props.get("trigger_description") {
            Some(v) => v.as_string().unwrap_or("")
            None => ""
          }
          out.push({ id, description, trigger_description })
        }
      }
      out
    }
    None => []
  }
}

///|
/// Create a GlobalShortcuts session (`org.freedesktop.portal.GlobalShortcuts.CreateSession`).
pub async fn PortalClient::shortcuts_create_session(
  self : PortalClient,
  cancellable? : &@Gio.IsCancellable,
) -> String raise @LinuxRuntime.GError {
  let token = next_portal_token()
  let session_token = "mbt_gs_\{portal_token_seq.val}"
  let request_path = predicted_request_path(self.conn, token)
  let (code, results) = self.await_request_response_async(
    request_path,
    async fn() raise @LinuxRuntime.GError {
      let params = @GLib.Variant::tuple_of([
        build_session_create_options(
          handle_token=token,
          session_handle_token=session_token,
        ),
      ])
      ignore(
        self.conn.call_method_async(
          Some(desktop_portal_bus),
          desktop_portal_path,
          "org.freedesktop.portal.GlobalShortcuts",
          "CreateSession",
          parameters=params,
          reply_type=@GLib.VariantType::new("(o)"),
          cancellable?,
        ),
      )
    },
  )
  if code != 0U {
    raise portal_error(code, "GlobalShortcuts.CreateSession failed with \{code}")
  }
  match extract_session_handle(results) {
    Some(sh) => sh
    None =>
      raise portal_error(
        2U,
        "GlobalShortcuts.CreateSession missing 'session_handle'",
      )
  }
}

///|
/// Bind global shortcuts (`org.freedesktop.portal.GlobalShortcuts.BindShortcuts`).
pub async fn PortalClient::shortcuts_bind(
  self : PortalClient,
  session_handle : String,
  shortcuts : Array[ShortcutSpec],
  parent_window? : String = "",
  cancellable? : &@Gio.IsCancellable,
) -> Array[BoundShortcut] raise @LinuxRuntime.GError {
  let token = next_portal_token()
  let request_path = predicted_request_path(self.conn, token)
  let (code, results) = self.await_request_response_async(
    request_path,
    async fn() raise @LinuxRuntime.GError {
      let params = @GLib.Variant::tuple_of([
        @GLib.Variant::new_object_path(session_handle),
        build_shortcuts_variant(shortcuts),
        parent_window,
        @GLib.Variant::dict_of([("handle_token", token)]),
      ])
      ignore(
        self.conn.call_method_async(
          Some(desktop_portal_bus),
          desktop_portal_path,
          "org.freedesktop.portal.GlobalShortcuts",
          "BindShortcuts",
          parameters=params,
          reply_type=@GLib.VariantType::new("(o)"),
          cancellable?,
        ),
      )
    },
  )
  if code != 0U {
    raise portal_error(code, "GlobalShortcuts.BindShortcuts failed with \{code}")
  }
  decode_bound_shortcuts(results)
}

///|
/// List bound global shortcuts (`org.freedesktop.portal.GlobalShortcuts.ListShortcuts`).
pub async fn PortalClient::shortcuts_list(
  self : PortalClient,
  session_handle : String,
  cancellable? : &@Gio.IsCancellable,
) -> Array[BoundShortcut] raise @LinuxRuntime.GError {
  let token = next_portal_token()
  let request_path = predicted_request_path(self.conn, token)
  let (code, results) = self.await_request_response_async(
    request_path,
    async fn() raise @LinuxRuntime.GError {
      let params = @GLib.Variant::tuple_of([
        @GLib.Variant::new_object_path(session_handle),
        @GLib.Variant::dict_of([("handle_token", token)]),
      ])
      ignore(
        self.conn.call_method_async(
          Some(desktop_portal_bus),
          desktop_portal_path,
          "org.freedesktop.portal.GlobalShortcuts",
          "ListShortcuts",
          parameters=params,
          reply_type=@GLib.VariantType::new("(o)"),
          cancellable?,
        ),
      )
    },
  )
  if code != 0U {
    raise portal_error(code, "GlobalShortcuts.ListShortcuts failed with \{code}")
  }
  decode_bound_shortcuts(results)
}

///|
/// Decode `GlobalShortcuts::Activated` / `Deactivated` `(osta{sv})` signal parameters.
pub fn decode_shortcut_event(
  params : @GLib.Variant,
) -> (String, String, UInt64, Map[String, @GLib.Variant])? {
  if params.type_string() != "(osta{sv})" || params.n_children() < 4UL {
    return None
  }
  let session_handle = extract_string_or_objpath(params.get_child_value(0UL)).unwrap_or(
    "",
  )
  let shortcut_id = params.get_child_value(1UL).as_string().unwrap_or("")
  let timestamp = params.get_child_value(2UL).as_uint64().unwrap_or(0UL)
  let options = params.get_child_value(3UL).as_dict().unwrap_or(Map([]))
  Some((session_handle, shortcut_id, timestamp, options))
}

fn connect_shortcut_signal(
  conn : @Gio.DBusConnection,
  member_name : String,
  f : (String, String, UInt64, Map[String, @GLib.Variant]) -> Unit,
  sender : String,
) -> @LinuxRuntime.Subscription {
  let sub_sender : String? = if sender.is_empty() { None } else { Some(sender) }
  let sub_id = conn.signal_subscribe(
    sub_sender,
    Some("org.freedesktop.portal.GlobalShortcuts"),
    Some(member_name),
    Some(desktop_portal_path),
    None,
    @Gio.DBusSignalFlags::empty(),
    fn(_conn, _sender_name, _obj_path, _iface, _signal_name, params) {
      match decode_shortcut_event(params) {
        Some((sh, id, ts, opts)) => f(sh, id, ts, opts)
        None => ()
      }
    },
  )
  dbus_signal_subscription(conn, sub_id)
}

///|
/// Subscribe to `org.freedesktop.portal.GlobalShortcuts::Activated`.
pub fn connect_shortcut_activated(
  conn : @Gio.DBusConnection,
  f : (String, String, UInt64, Map[String, @GLib.Variant]) -> Unit,
  sender? : String = desktop_portal_bus,
) -> @LinuxRuntime.Subscription {
  connect_shortcut_signal(conn, "Activated", f, sender)
}

///|
/// Subscribe to `org.freedesktop.portal.GlobalShortcuts::Deactivated`.
pub fn connect_shortcut_deactivated(
  conn : @Gio.DBusConnection,
  f : (String, String, UInt64, Map[String, @GLib.Variant]) -> Unit,
  sender? : String = desktop_portal_bus,
) -> @LinuxRuntime.Subscription {
  connect_shortcut_signal(conn, "Deactivated", f, sender)
}

///|
/// Query `org.a11y.Bus` (`/org/a11y/bus`, `org.a11y.Status.ScreenReaderEnabled`).
/// Returns `false` gracefully when `org.a11y.Bus` is unavailable (e.g. headless).
pub async fn is_screen_reader_enabled(
  conn : @Gio.DBusConnection,
  cancellable? : &@Gio.IsCancellable,
) -> Bool noraise {
  let reply = conn.call_method_async(
    Some("org.a11y.Bus"),
    "/org/a11y/bus",
    "org.freedesktop.DBus.Properties",
    "Get",
    parameters=@GLib.Variant::tuple_of([
      "org.a11y.Status",
      "ScreenReaderEnabled",
    ]),
    reply_type=@GLib.VariantType::new("(v)"),
    cancellable?,
  ) catch {
    _ => return false
  }
  unwrap_variant(reply).as_bool().unwrap_or(false)
}

///|
/// Query whether a screen reader is active via `org.a11y.Bus`.
pub async fn PortalClient::is_screen_reader_enabled(
  self : PortalClient,
  cancellable? : &@Gio.IsCancellable,
) -> Bool noraise {
  is_screen_reader_enabled(self.conn, cancellable?)
}

///|
/// Decode `org.freedesktop.DBus.Properties::PropertiesChanged` for `org.a11y.Status`
/// and extract `ScreenReaderEnabled` if present.
pub fn decode_a11y_screen_reader_changed(params : @GLib.Variant) -> Bool? {
  if params.type_string() != "(sa{sv}as)" || params.n_children() < 2UL {
    return None
  }
  match params.get_child_value(0UL).as_string() {
    Some("org.a11y.Status") =>
      match params.get_child_value(1UL).as_dict() {
        Some(changed) =>
          match changed.get("ScreenReaderEnabled") {
            Some(v) => v.as_bool()
            None => None
          }
        None => None
      }
    _ => None
  }
}

///|
/// Watch `org.a11y.Status.ScreenReaderEnabled` property changes on `org.a11y.Bus`.
pub fn watch_a11y_status(
  conn : @Gio.DBusConnection,
  on_change : (Bool) -> Unit,
  sender? : String = "org.a11y.Bus",
) -> @LinuxRuntime.Subscription {
  let sub_sender : String? = if sender.is_empty() { None } else { Some(sender) }
  let sub_id = conn.signal_subscribe(
    sub_sender,
    Some("org.freedesktop.DBus.Properties"),
    Some("PropertiesChanged"),
    Some("/org/a11y/bus"),
    Some("org.a11y.Status"),
    @Gio.DBusSignalFlags::empty(),
    fn(_conn, _sender_name, _obj_path, _iface, _signal_name, params) {
      match decode_a11y_screen_reader_changed(params) {
        Some(enabled) => on_change(enabled)
        None => ()
      }
    },
  )
  dbus_signal_subscription(conn, sub_id)
}