///|
test "gst: init_check, version_string, parse_launch fakesrc->fakesink EOS, 0 leaks" {
  assert_true(@Gst.init_check())
  assert_true(@Gst.is_initialized())
  assert_true(@Gst.version_string().contains("GStreamer"))

  let before_obj = @GtkRuntime.live_gobjects()
  let before_cls = @GtkRuntime.live_closures()

  fn scope() -> Unit raise {
    let pipe = @Gst.parse_launch("fakesrc num-buffers=3 ! fakesink")
    let bus = pipe.get_bus().unwrap()
    let ret = pipe.set_state(@Gst.State::Playing)
    assert_true(ret != @Gst.StateChangeReturn::Failure)
    match bus.timed_pop_filtered(2_000_000_000UL, @Gst.MessageType::eos()) {
      Some(_msg) => ()
      None => abort("timed out waiting for GStreamer EOS on fakesrc pipeline")
    }
    ignore(pipe.set_state(@Gst.State::Null))
  }

  scope()
  assert_eq(@GtkRuntime.live_gobjects(), before_obj)
  assert_eq(@GtkRuntime.live_closures(), before_cls)
}
