///|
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
  after? : Bool = false,
) -> UInt64 {
  if !self.register_script_message_handler(name, world_name?) {
    return 0UL
  }
  self.connect_script_message_received(
    fn(_mgr, val) { f(val) },
    detail=name,
    after~,
  ).raw()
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
