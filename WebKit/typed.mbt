///|
/// - **Overlay**: raii-async
///
/// Hand-written idiomatic helpers for `WebKit` (never overwritten by `LinuxTools`).

///|
extern "C" fn c_webkit_is_available() -> Bool = "mbt_webkit_is_available"

///|
/// Return `true` if `libwebkitgtk-6.0.so.4` can be loaded at runtime via `dlopen`.
pub fn is_available() -> Bool {
  c_webkit_is_available()
}

///|
/// Construct a `WebKit.WebView` with construct-only properties such as
/// `"web-context"`, `"network-session"`, `"settings"`, or `"user-content-manager"`.
pub fn WebView::new_with_properties(
  props : ArrayView[(String, @GObject.Value)],
) -> WebView {
  let obj = @GObject.Object::new_with_props(WebView::static_gtype(), props)
  WebView::from_gobject(obj.as_gobject())
}

///|
/// Register a `window.webkit.messageHandlers.<name>.postMessage(...)` handler
/// (optionally scoped to `world_name`) and connect `script-message-received::<name>`.
/// Returns the raw signal handler ID (`0UL` if registration failed).
pub fn UserContentManager::on_script_message(
  self : UserContentManager,
  world_name? : String,
  name : String,
  f : (@JavaScriptCore.Value) -> Unit,
  after~ : Bool = false,
) -> UInt64 {
  if !self.register_script_message_handler(name, world_name?) {
    return 0UL
  }
  self
  .connect_script_message_received(
    fn(_mgr, val) { f(val) },
    detail=name,
    after~,
  )
  .raw()
}

///|
/// Evaluate NUL-terminated `script` asynchronously in `self` (`length = -1`).
pub async fn WebView::evaluate_js_async(
  self : WebView,
  script : String,
  world_name? : String,
  source_uri? : String,
  cancellable? : &@Gio.IsCancellable,
) -> @JavaScriptCore.Value raise @LinuxRuntime.GError {
  self.evaluate_javascript_async(
    script,
    -1L,
    world_name?,
    source_uri?,
    cancellable?,
  )
}

///|
/// Construct a `WebKit.WebView` with `settings` (and optional `user_content_manager`)
/// bound as construct-only properties.
pub fn WebView::new_with_settings(
  settings : &IsSettings,
  user_content_manager? : &IsUserContentManager,
) -> WebView {
  let props : Array[(String, @GObject.Value)] = [
    ("settings", @GObject.Value::from_object(Some(settings))),
  ]
  match user_content_manager {
    Some(ucm) =>
      props.push(
        ("user-content-manager", @GObject.Value::from_object(Some(ucm))),
      )
    None => ()
  }
  WebView::new_with_properties(props)
}

///|
/// Load inline HTML `content` into `self` with a default `base_uri="about:blank"`.
pub fn WebView::load_html_with_base(
  self : WebView,
  content : String,
  base_uri~ : String = "about:blank",
) -> Unit {
  self.load_html(content, base_uri~)
}

///|
/// Evaluate `script` asynchronously in `self` and coerce the result to `String`.
pub async fn WebView::eval_js_string_async(
  self : WebView,
  script : String,
  world_name? : String,
  source_uri? : String,
  cancellable? : &@Gio.IsCancellable,
) -> String raise @LinuxRuntime.GError {
  let val = self.evaluate_js_async(
    script,
    world_name?,
    source_uri?,
    cancellable?,
  )
  val.to_str()
}

///|
/// Evaluate `script` asynchronously in `self` and coerce the result to `Bool`.
pub async fn WebView::eval_js_bool_async(
  self : WebView,
  script : String,
  world_name? : String,
  source_uri? : String,
  cancellable? : &@Gio.IsCancellable,
) -> Bool raise @LinuxRuntime.GError {
  let val = self.evaluate_js_async(
    script,
    world_name?,
    source_uri?,
    cancellable?,
  )
  val.to_boolean()
}

///|
/// Evaluate `script` asynchronously in `self` and coerce the result to `Int`.
pub async fn WebView::eval_js_int_async(
  self : WebView,
  script : String,
  world_name? : String,
  source_uri? : String,
  cancellable? : &@Gio.IsCancellable,
) -> Int32 raise @LinuxRuntime.GError {
  let val = self.evaluate_js_async(
    script,
    world_name?,
    source_uri?,
    cancellable?,
  )
  val.to_int32()
}

///|
/// Construct a `WebKit.Settings` with common embedded app defaults.
pub fn Settings::new_app_defaults(
  javascript~ : Bool = true,
  developer_extras~ : Bool = false,
  smooth_scrolling~ : Bool = true,
  hardware_acceleration~ : HardwareAccelerationPolicy = HardwareAccelerationPolicy::Always,
) -> Settings {
  let settings = Settings::new()
  settings.set_enable_javascript(javascript)
  settings.set_enable_developer_extras(developer_extras)
  settings.set_enable_smooth_scrolling(smooth_scrolling)
  settings.set_hardware_acceleration_policy(hardware_acceleration)
  settings
}

///|
/// Create and register a `UserScript` on `self` (optionally scoped to `world_name`)
/// and return the created `UserScript`.
pub fn UserContentManager::add_user_script(
  self : UserContentManager,
  source : String,
  injected_frames~ : UserContentInjectedFrames = UserContentInjectedFrames::TopFrame,
  injection_time~ : UserScriptInjectionTime = UserScriptInjectionTime::End,
  world_name? : String,
  allow_list? : ArrayView[String],
  block_list? : ArrayView[String],
) -> UserScript {
  let script = match world_name {
    Some(world) =>
      UserScript::new_for_world(
        source,
        injected_frames,
        injection_time,
        world,
        allow_list?,
        block_list?,
      )
    None =>
      UserScript::new(
        source,
        injected_frames,
        injection_time,
        allow_list?,
        block_list?,
      )
  }
  self.add_script(script)
  script
}

///|
/// Create and register a `UserStyleSheet` on `self` (optionally scoped to `world_name`)
/// and return the created `UserStyleSheet`.
pub fn UserContentManager::add_user_style_sheet(
  self : UserContentManager,
  source : String,
  injected_frames~ : UserContentInjectedFrames = UserContentInjectedFrames::AllFrames,
  level~ : UserStyleLevel = UserStyleLevel::User,
  world_name? : String,
  allow_list? : ArrayView[String],
  block_list? : ArrayView[String],
) -> UserStyleSheet {
  let sheet = match world_name {
    Some(world) =>
      UserStyleSheet::new_for_world(
        source,
        injected_frames,
        level,
        world,
        allow_list?,
        block_list?,
      )
    None =>
      UserStyleSheet::new(
        source,
        injected_frames,
        level,
        allow_list?,
        block_list?,
      )
  }
  self.add_style_sheet(sheet)
  sheet
}

///|
/// Configure persistent storage path and cookie accept policy on `self` in one call.
pub fn CookieManager::configure_storage(
  self : CookieManager,
  filename : String,
  storage~ : CookiePersistentStorage = CookiePersistentStorage::Sqlite,
  accept_policy~ : CookieAcceptPolicy = CookieAcceptPolicy::NoThirdParty,
) -> Unit {
  self.set_persistent_storage(filename, storage)
  self.set_accept_policy(accept_policy)
}

///|
/// Subscribe to `load-changed` and invoke `f(self)` when `LoadEvent::Finished` fires.
pub fn WebView::on_load_finished(
  self : WebView,
  f : (WebView) -> Unit,
  after~ : Bool = false,
) -> @LinuxRuntime.SignalHandlerId {
  self.connect_load_changed(
    fn(wv, ev) { if ev == LoadEvent::Finished { f(wv) } },
    after~,
  )
}

///|
/// Subscribe to `notify::title` and invoke `f(self, title)` whenever the page title changes.
pub fn WebView::on_title_changed(
  self : WebView,
  f : (WebView, String) -> Unit,
  after~ : Bool = false,
) -> @LinuxRuntime.SignalHandlerId {
  self.connect_notify(
    fn(wv, _pspec) { f(wv, wv.title()) },
    detail="title",
    after~,
  )
}
