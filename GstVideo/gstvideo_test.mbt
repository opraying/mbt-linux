///|
test "gstvideo: VideoInfo::set_format & to_caps roundtrip" {
  @Gst.init_()
  let info = @GstVideo.VideoInfo::new()
  assert_true(info.set_format(@GstVideo.VideoFormat::Rgba, 1280U, 720U))
  let caps = info.to_caps()
  let caps_str = caps.to_str()
  assert_true(caps_str.contains("RGBA"))
  assert_true(caps_str.contains("1280"))
  assert_true(caps_str.contains("720"))
}
