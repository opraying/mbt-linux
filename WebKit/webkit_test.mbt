///|
test "webkit: version, Settings, WebView::new & load_html, 0 closure leaks" {
  assert_true(@Gtk.init_check())
  assert_true(@WebKit.get_major_version() >= 2U)
  let before_cls = @LinuxRuntime.live_closures()

  fn scope() -> Unit raise {
    let settings = @WebKit.Settings::new()
    settings.set_enable_javascript(true)
    settings.set_hardware_acceleration_policy(
      @WebKit.HardwareAccelerationPolicy::Never,
    )
    assert_true(settings.get_enable_javascript())

    let view = @WebKit.WebView::new()
    view.set_settings(settings)
    assert_true(view.get_settings().get_enable_javascript())
    view.load_html("<!doctype html><html><body><h1>MoonBit WebKit</h1></body></html>")
  }

  scope()
  let _ = @LinuxRuntime.main_iterate_pending()
  assert_eq(@LinuxRuntime.live_closures(), before_cls)
}
