///|
test "gstapp: LNX-08 AppSink pull_sample from videotestsrc pipeline" {
  @Gst.init_()
  let before_obj = @LinuxRuntime.live_gobjects()
  let before_box = @LinuxRuntime.live_boxed()
  fn scope() -> Unit raise {
    let pipe = @Gst.parse_launch(
      "videotestsrc num-buffers=2 ! video/x-raw,format=RGBA,width=16,height=12 ! appsink name=sink",
    )
    let bin : @Gst.Bin = @LinuxRuntime.cast(pipe).unwrap()
    let elem = bin.get_by_name("sink").unwrap()
    let sink : @GstApp.AppSink = @LinuxRuntime.cast(elem).unwrap()
    let _ = pipe.set_state(@Gst.State::Playing)
    match sink.try_pull_sample(2_000_000_000UL) {
      Some(sample) => {
        assert_true(sample.buffer() is Some(_))
        assert_true(sample.caps() is Some(_))
      }
      None => abort("expected sample from AppSink")
    }
    let _ = pipe.set_state(@Gst.State::Null)
  }
  scope()
  assert_eq(@LinuxRuntime.live_gobjects(), before_obj)
  assert_eq(@LinuxRuntime.live_boxed(), before_box)
}
