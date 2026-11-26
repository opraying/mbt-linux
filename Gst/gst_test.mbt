///|
test "gst: init_check, version_string, parse_launch fakesrc->fakesink EOS, 0 leaks" {
  assert_true(@Gst.init_check())
  assert_true(@Gst.is_initialized())
  assert_true(@Gst.version_string().contains("GStreamer"))

  let before_obj = @LinuxRuntime.live_gobjects()
  let before_cls = @LinuxRuntime.live_closures()

  fn scope() -> Unit raise {
    let pipe = @Gst.parse_launch("fakesrc num-buffers=3 ! fakesink")
    let bus = pipe.bus().unwrap()
    let ret = pipe.set_state(@Gst.State::Playing)
    assert_true(ret != @Gst.StateChangeReturn::Failure)
    match
      bus.timed_pop_filtered(2_000_000_000UL, types=@Gst.MessageType::eos()) {
      Some(_msg) => ()
      None => abort("timed out waiting for GStreamer EOS on fakesrc pipeline")
    }
    ignore(pipe.set_state(@Gst.State::Null))
  }

  scope()
  assert_eq(@LinuxRuntime.live_gobjects(), before_obj)
  assert_eq(@LinuxRuntime.live_closures(), before_cls)
}

///|
test "gst: parse_launch fakesrc->fakesink wait_eos_async, 0 leaks" {
  assert_true(@Gst.init_check())
  let before_obj = @LinuxRuntime.live_gobjects()
  let before_cls = @LinuxRuntime.live_closures()

  @LinuxRuntime.run_async_with_glib(async fn() {
    let pipe = @Gst.parse_launch("fakesrc num-buffers=5 ! fakesink")
    defer ignore(pipe.set_state(@Gst.State::Null))
    let ret = pipe.set_state(@Gst.State::Playing)
    assert_true(ret != @Gst.StateChangeReturn::Failure)
    pipe.wait_eos_async()
  })

  @LinuxRuntime.pump_glib_events_ms(0)
  assert_eq(@LinuxRuntime.live_gobjects(), before_obj)
  assert_eq(@LinuxRuntime.live_closures(), before_cls)
}
