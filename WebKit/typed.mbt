///|
/// Hand-written idiomatic helpers for `WebKit` (never overwritten by `LinuxTools`).

///|
/// Construct a `WebKit.WebView` with construct-only properties such as
/// `"web-context"`, `"network-session"`, `"settings"`, or `"user-content-manager"`.
pub fn WebView::new_with_properties(
  props : Array[(String, @GObject.Value)],
) -> WebView {
  let obj = @GObject.Object::new_with_props(WebView::static_gtype(), props)
  WebView::from_gobject(obj.as_gobject())
}
