///|
test "gstaudio: AudioFormat, AudioInfo::new_from_caps & to_caps" {
  @Gst.init_()
  assert_true(
    @GstAudio.AudioFormat::S16le.to_raw() !=
    @GstAudio.AudioFormat::UnknownValue.to_raw(),
  )
  let caps = @Gst.Caps::from_string(
    "audio/x-raw, format=S16LE, layout=interleaved, rate=48000, channels=2",
  ).unwrap()
  let info = @GstAudio.AudioInfo::new_from_caps(caps).unwrap()
  let roundtrip = info.to_caps()
  assert_true(roundtrip.to_str().contains("48000"))
}
