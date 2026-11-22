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

  // LNX-08 VideoInfo::from_caps + Buffer::map_read + VideoFrame::map_read
  let parsed = @GstVideo.VideoInfo::from_caps(caps).unwrap()
  assert_eq(parsed.width(), 1280)
  assert_eq(parsed.height(), 720)
  assert_eq(parsed.format(), @GstVideo.VideoFormat::Rgba)

  let small_info = @GstVideo.VideoInfo::new()
  assert_true(small_info.set_format(@GstVideo.VideoFormat::Rgba, 8U, 4U))
  let raw_bytes = Bytes::make(8 * 4 * 4, b'\x42')
  let buf = @Gst.Buffer::new_memdup(raw_bytes)
  let mapped_buf = buf.map_read().unwrap()
  assert_eq(mapped_buf.length(), 128)
  assert_eq(mapped_buf[0], b'\x42')

  let frame = @GstVideo.VideoFrame::map_read(buf, small_info).unwrap()
  assert_eq(frame.width, 8)
  assert_eq(frame.height, 4)
  assert_eq(frame.format, @GstVideo.VideoFormat::Rgba)
  assert_eq(frame.data.length(), 128)
}
