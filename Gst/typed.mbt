///|
/// Hand-written GStreamer initialization helpers (`gst_init` / `gst_init_check`).

///|
extern "C" fn c_gst_init_void() -> Unit = "mbt_gst_init_void"

///|
extern "C" fn c_gst_init_check() -> Bool = "mbt_gst_init_check"

///|
/// Initializes GStreamer (`gst_init(NULL, NULL)`). Safe to call multiple times.
pub fn init_() -> Unit {
  c_gst_init_void()
}

///|
/// Initializes GStreamer, raising `@GtkRuntime.GError` if initialization fails.
pub fn init_check() -> Bool raise @GtkRuntime.GError {
  let ok = c_gst_init_check()
  @GtkRuntime.check_gerror()
  ok
}
