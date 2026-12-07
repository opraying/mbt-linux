///|
test "audio-wb: unclosed output/input GC finalization under active GIL + OOB bounds" {
  let sub = @LinuxRuntime.on_timeout(5000, fn() { () }, once=true)

  // 1. Drop unclosed running output & input streams to exercise async dispose
  //    worker from GC finalizer (must never release GIL or pthread_join inside
  //    finalizer).
  fn drop_unclosed() -> Unit raise {
    for _ in 0..<4 {
      let out = AudioOutputStream::open(
        sample_rate=48000,
        channels=2,
        buffer_frames=512,
        prefer_backend=AudioBackend::NullSink,
        allow_null_fallback=true,
      )
      ignore(out.start())
      let _ = out.push_f32_samples(FixedArray::make(64, 0.25F))

      let inp = AudioInputStream::open(
        sample_rate=48000,
        channels=2,
        buffer_frames=512,
        prefer_backend=AudioBackend::NullSink,
        allow_null_fallback=true,
      )
      ignore(inp.start())
      let _ = inp.inject_test_samples(FixedArray::make(64, 0.5F))
    }
  }

  drop_unclosed()

  // 2. OOB sample_count / undersized out buffers / invalid new_state checks
  let out = AudioOutputStream::open(
    sample_rate=48000,
    channels=2,
    buffer_frames=512,
    prefer_backend=AudioBackend::NullSink,
    allow_null_fallback=true,
  )
  let small_f32 : FixedArray[Float] = FixedArray::make(4, 0.1F)
  // Pass sample_count >> array length (must clamp to 4 samples = 2 frames, 0 OOB)
  assert_eq(c_audio_stream_push_f32(out.handle, small_f32, 999999), 2)
  assert_eq(c_audio_stream_push_f32(out.handle, small_f32, -10), 0)
  // Invalid new_state rejected
  assert_eq(c_audio_stream_set_state(out.handle, 99), 0)
  assert_eq(c_audio_stream_set_state(out.handle, -1), 0)
  assert_eq(c_audio_stream_set_state(out.handle, 2), 0)
  // Undersized stats arrays ignored safely (no heap overflow)
  let tiny_i32 : FixedArray[Int32] = FixedArray::make(2, 77)
  let tiny_u64 : FixedArray[UInt64] = FixedArray::make(1, 88UL)
  c_audio_stream_stats(out.handle, tiny_i32, tiny_u64)
  assert_eq(tiny_i32[0], 77)
  assert_eq(tiny_u64[0], 88UL)
  out.close()

  let inp = AudioInputStream::open(
    sample_rate=48000,
    channels=2,
    buffer_frames=512,
    prefer_backend=AudioBackend::NullSink,
    allow_null_fallback=true,
  )
  assert_eq(c_audio_input_inject_f32(inp.handle, small_f32, 999999), 2)
  assert_eq(c_audio_input_inject_f32(inp.handle, small_f32, -5), 0)
  let pull_buf : FixedArray[Float] = FixedArray::make(4, 0.0F)
  assert_eq(c_audio_input_pull_f32(inp.handle, pull_buf, 999999), 2)
  assert_eq(c_audio_input_pull_f32(inp.handle, pull_buf, -5), 0)
  assert_eq(c_audio_input_set_state(inp.handle, 99), 0)
  c_audio_input_stats(inp.handle, tiny_i32, tiny_u64)
  assert_eq(tiny_i32[0], 77)
  assert_eq(tiny_u64[0], 88UL)
  inp.close()

  // Undersized decode out_meta must not overflow
  let tiny_meta : FixedArray[Int32] = FixedArray::make(2, 55)
  let dec_empty = c_audio_decode_bytes(b"invalid", 0, 7, tiny_meta)
  assert_eq(dec_empty.length(), 0)
  assert_eq(tiny_meta[0], 55)

  sub.cancel()
  let _ = @LinuxRuntime.main_iterate_pending()
}
