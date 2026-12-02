///|
test "audio: invalid params raise AudioError" {
  let bad_rate : @Audio.AudioError? = try {
    let _ = @Audio.AudioOutputStream::open(sample_rate=100)
    None
  } catch {
    e => Some(e)
  }
  assert_true(bad_rate is Some(_))

  let bad_ch : @Audio.AudioError? = try {
    let _ = @Audio.AudioOutputStream::open(channels=0)
    None
  } catch {
    e => Some(e)
  }
  assert_true(bad_ch is Some(_))
}

///|
test "audio: ring buffer, start/suspend/resume/close lifecycle, sample-frame clock" {
  let _pulse = @Audio.is_pulse_available()
  let _alsa = @Audio.is_alsa_available()

  let stream = @Audio.AudioOutputStream::open(
    sample_rate=48000,
    channels=2,
    buffer_frames=2048,
    prefer_backend=@Audio.AudioBackend::NullSink,
    app_name="mbt-linux-audio-test",
    stream_name="sine-test",
  )
  assert_eq(stream.sample_rate(), 48000)
  assert_eq(stream.channels(), 2)
  assert_eq(stream.backend(), @Audio.AudioBackend::NullSink)
  assert_eq(stream.state(), @Audio.AudioState::Suspended)
  assert_eq(stream.played_frames(), 0UL)

  // Push 512 stereo frames (1024 f32 samples) while suspended
  let samples = FixedArray::make(512 * 2, Float::from_double(0.25))
  let pushed1 = stream.push_f32_samples(samples)
  assert_eq(pushed1, 512)
  assert_eq(stream.buffered_frames(), 512)
  assert_eq(stream.written_frames(), 512UL)

  // Push raw f32 bytes (256 stereo frames = 2048 bytes)
  let raw_bytes = Bytes::make(256 * 2 * 4, b'\x00')
  let pushed2 = stream.push_f32_bytes(raw_bytes)
  assert_eq(pushed2, 256)
  assert_eq(stream.buffered_frames(), 768)
  assert_eq(stream.written_frames(), 768UL)

  // Start playback and let the playback thread advance the sample-frame clock
  assert_true(stream.start())
  assert_eq(stream.state(), @Audio.AudioState::Running)
  @LinuxRuntime.pump_glib_events_ms(45)

  let c1 = stream.clock()
  assert_eq(c1.state, @Audio.AudioState::Running)
  assert_true(c1.played_frames > 0UL)
  assert_true(c1.current_time_sec() > 0.0)

  // Suspend: clock must freeze while suspended
  assert_true(stream.suspend())
  assert_eq(stream.state(), @Audio.AudioState::Suspended)
  @LinuxRuntime.pump_glib_events_ms(20)
  let paused_frames = stream.played_frames()
  @LinuxRuntime.pump_glib_events_ms(30)
  assert_eq(stream.played_frames(), paused_frames)

  // Clear buffer + push + resume
  stream.clear_buffer()
  assert_eq(stream.buffered_frames(), 0)
  let pushed3 = stream.push_f32_array([0.0F, 0.0F, 0.5F, -0.5F])
  assert_eq(pushed3, 2)
  assert_true(stream.resume_())
  @LinuxRuntime.pump_glib_events_ms(35)
  assert_true(stream.played_frames() > paused_frames)

  // Close is idempotent and rejects subsequent pushes
  stream.close()
  stream.close()
  assert_eq(stream.state(), @Audio.AudioState::Closed)
  assert_eq(stream.push_f32_samples(samples), -1)
  assert_true(!stream.start())
}

///|
test "audio: Auto backend opens cleanly with null fallback and GC finalizer" {
  fn scope() -> Unit raise {
    let s = @Audio.AudioOutputStream::open(
      sample_rate=44100,
      channels=1,
      buffer_frames=1024,
      allow_null_fallback=true,
    )
    assert_eq(s.sample_rate(), 44100)
    assert_eq(s.channels(), 1)
    assert_eq(s.state(), @Audio.AudioState::Suspended)
    assert_true(s.start())
    @LinuxRuntime.pump_glib_events_ms(25)
    assert_true(s.played_frames() > 0UL)
    s.close()
  }
  scope()
}

///|
test "audio: AudioInputStream NullSink inject and pull" {
  let mic = @Audio.AudioInputStream::open(
    sample_rate=48000,
    channels=2,
    buffer_frames=1024,
    prefer_backend=@Audio.AudioBackend::NullSink,
    app_name="mbt-linux-mic-test",
    stream_name="mic-in",
  )
  assert_eq(mic.sample_rate(), 48000)
  assert_eq(mic.channels(), 2)
  assert_eq(mic.backend(), @Audio.AudioBackend::NullSink)
  assert_eq(mic.state(), @Audio.AudioState::Suspended)
  assert_true(mic.start())
  assert_eq(mic.state(), @Audio.AudioState::Running)

  let src : FixedArray[Float] = [0.25F, -0.25F, 0.5F, -0.5F, 0.75F, -0.75F]
  assert_eq(mic.inject_test_samples(src), 3)
  assert_eq(mic.available_frames(), 3)
  assert_eq(mic.captured_frames(), 3UL)

  let dst = FixedArray::make(6, 0.0F)
  assert_eq(mic.pull_f32_samples(dst), 3)
  assert_eq(dst[0], 0.25F)
  assert_eq(dst[1], -0.25F)
  assert_eq(dst[4], 0.75F)
  assert_eq(dst[5], -0.75F)
  assert_eq(mic.available_frames(), 0)

  assert_true(mic.suspend())
  assert_eq(mic.state(), @Audio.AudioState::Suspended)
  mic.close()
  assert_eq(mic.state(), @Audio.AudioState::Closed)
  assert_eq(mic.pull_f32_samples(dst), -1)
}

///|
test "audio: decode_audio_bytes WAV PCM16 and invalid bytes error" {
  let _gst = @Audio.is_gstreamer_available()
  // Build a minimal 4-frame mono 16-bit 44100 Hz PCM WAV
  let wav = Bytes::from_array([
    b'R', b'I', b'F', b'F', 44, 0, 0, 0, b'W', b'A', b'V', b'E', b'f', b'm', b't',
    b' ', 16, 0, 0, 0, 1, 0, 1, 0, 0x44, 0xAC, 0, 0, 0x88, 0x58, 0x01, 0, 2, 0, 16,
    0, b'd', b'a', b't', b'a', 8, 0, 0, 0, 0x00, 0x00, 0x00, 0x40, 0x00, 0xC0, 0xFF,
    0x7F,
  ])
  let dec = @Audio.decode_audio_bytes(wav[:])
  assert_eq(dec.sample_rate, 44100)
  assert_eq(dec.channels, 1)
  assert_eq(dec.frames, 4)
  assert_eq(dec.samples.length(), 4)
  assert_eq(dec.samples[0], 0.0F)
  assert_eq(dec.samples[1], 0.5F)
  assert_eq(dec.samples[2], -0.5F)

  let bad : @Audio.AudioError? = try {
    let _ = @Audio.decode_audio_bytes(b"not-valid-audio"[:])
    None
  } catch {
    e => Some(e)
  }
  assert_true(bad is Some(_))

  // Crafted WAV with 0xFFFFFFFF chunk_size must not overflow/infinite-loop
  let bad_wav = Bytes::from_array([
    b'R', b'I', b'F', b'F', 20, 0, 0, 0, b'W', b'A', b'V', b'E', b'J', b'U', b'N',
    b'K', 0xFF, 0xFF, 0xFF, 0xFF, 0, 0, 0, 0,
  ])
  let bad2 : @Audio.AudioError? = try {
    let _ = @Audio.decode_audio_bytes(bad_wav[:])
    None
  } catch {
    e => Some(e)
  }
  assert_true(bad2 is Some(_))
}
