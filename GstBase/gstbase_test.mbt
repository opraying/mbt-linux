///|
test "gstbase: Adapter construction and clear, 0 leaks" {
  @Gst.init_()
  let before_obj = @LinuxRuntime.live_gobjects()
  let before_cls = @LinuxRuntime.live_closures()

  fn scope() -> Unit raise {
    let adapter = @GstBase.Adapter::new()
    assert_eq(adapter.available(), 0UL)
    adapter.clear()
    assert_eq(adapter.available(), 0UL)
  }

  scope()
  assert_eq(@LinuxRuntime.live_gobjects(), before_obj)
  assert_eq(@LinuxRuntime.live_closures(), before_cls)
}
