///|
/// - **Overlay**: c-procedural
///
/// Lazy `dlopen`/`dlsym` native float32 interleaved PCM audio output stream for
/// Linux `AudioContext` backends (PulseAudio / PipeWire-pulse -> ALSA ->
/// clock-paced headless NullSink), with **0 extra `DT_NEEDED`** on headless or
/// non-audio binaries.

///|
/// Error raised when opening or configuring an `AudioOutputStream` fails.
#derive(Eq, Debug)
pub suberror AudioError {
  AudioError(message~ : String)
}

///|
pub extend AudioError with Eq::{equal, not_equal}

///|
pub extend AudioError with @debug.Debug::{to_repr}

///|
pub impl Show for AudioError with fn output(self, logger) {
  match self {
    AudioError(message~) => logger.write_string("AudioError: \{message}")
  }
}

///|
pub extend AudioError with Show::{output, to_string}

///|
/// Lifecycle state of an `AudioOutputStream` (matching Web Audio `AudioContextState`).
#derive(Eq, Debug)
pub(all) enum AudioState {
  Suspended
  Running
  Closed
}

///|
pub extend AudioState with Eq::{equal, not_equal}

///|
pub extend AudioState with @debug.Debug::{to_repr}

///|
/// Native audio output backend selected at runtime via lazy `dlopen`.
#derive(Eq, Debug)
pub(all) enum AudioBackend {
  Auto
  PulseAudio
  Alsa
  NullSink
}

///|
pub extend AudioBackend with Eq::{equal, not_equal}

///|
pub extend AudioBackend with @debug.Debug::{to_repr}

///|
fn AudioBackend::to_raw(self : AudioBackend) -> Int32 {
  match self {
    Auto => 0
    PulseAudio => 1
    Alsa => 2
    NullSink => 3
  }
}

///|
fn AudioBackend::from_raw(raw : Int32) -> AudioBackend {
  match raw {
    1 => PulseAudio
    2 => Alsa
    3 => NullSink
    _ => Auto
  }
}

///|
fn AudioState::from_raw(raw : Int32) -> AudioState {
  match raw {
    0 => Suspended
    1 => Running
    _ => Closed
  }
}

///|
/// Point-in-time clock and ring-buffer statistics for an `AudioOutputStream`.
#derive(Eq, Debug)
pub(all) struct AudioClock {
  state : AudioState
  backend : AudioBackend
  sample_rate : Int32
  channels : Int32
  played_frames : UInt64
  written_frames : UInt64
  buffered_frames : Int32
  capacity_frames : Int32
  underrun_count : UInt64
  latency_us : UInt64
}

///|
pub extend AudioClock with Eq::{equal, not_equal}

///|
pub extend AudioClock with @debug.Debug::{to_repr}

///|
/// Current rendered playback position in seconds (`played_frames / sample_rate`).
pub fn AudioClock::current_time_sec(self : AudioClock) -> Double {
  if self.sample_rate <= 0 {
    return 0.0
  }
  self.played_frames.to_double() / self.sample_rate.to_double()
}

///|
type StreamHandle

///|
#external
priv type NullableStreamHandle

///|
/// Managed native float32 interleaved PCM audio output stream with an internal
/// C ring buffer and dedicated playback thread. Automatically closed on GC
/// finalization or explicitly via `AudioOutputStream::close`.
pub struct AudioOutputStream {
  priv handle : StreamHandle
  priv sample_rate : Int32
  priv channels : Int32
  priv backend : AudioBackend
}

///|
#borrow(p)
extern "C" fn c_audio_is_null(p : NullableStreamHandle) -> Int32 = "mbt_audio_is_null"

///|
#borrow(p)
extern "C" fn c_audio_assume_stream(p : NullableStreamHandle) -> StreamHandle = "mbt_audio_assume_stream"

///|
#borrow(h)
extern "C" fn c_audio_keep_alive(h : StreamHandle) -> Unit = "mbt_audio_keep_alive_stream"

///|
extern "C" fn c_audio_is_pulse_available() -> Int32 = "mbt_audio_is_pulse_available"

///|
extern "C" fn c_audio_is_alsa_available() -> Int32 = "mbt_audio_is_alsa_available"

///|
extern "C" fn c_audio_take_last_err() -> String = "mbt_audio_take_last_err"

///|
#borrow(app_name, stream_name)
extern "C" fn c_audio_stream_open(
  sample_rate : Int32,
  channels : Int32,
  buffer_frames : Int32,
  prefer_backend : Int32,
  allow_null_fallback : Int32,
  app_name : String,
  stream_name : String,
) -> NullableStreamHandle = "mbt_audio_stream_open"

///|
#borrow(h, samples)
extern "C" fn c_audio_stream_push_f32(
  h : StreamHandle,
  samples : FixedArray[Float],
  sample_count : Int32,
) -> Int32 = "mbt_audio_stream_push_f32"

///|
#borrow(h, pcm_bytes)
extern "C" fn c_audio_stream_push_f32_bytes(
  h : StreamHandle,
  pcm_bytes : Bytes,
) -> Int32 = "mbt_audio_stream_push_f32_bytes"

///|
#borrow(h)
extern "C" fn c_audio_stream_set_state(
  h : StreamHandle,
  state : Int32,
) -> Int32 = "mbt_audio_stream_set_state"

///|
#borrow(h)
extern "C" fn c_audio_stream_clear_buffer(h : StreamHandle) -> Unit = "mbt_audio_stream_clear_buffer"

///|
#borrow(h)
extern "C" fn c_audio_stream_close(h : StreamHandle) -> Unit = "mbt_audio_stream_close"

///|
#borrow(h, out_i32, out_u64)
extern "C" fn c_audio_stream_stats(
  h : StreamHandle,
  out_i32 : FixedArray[Int32],
  out_u64 : FixedArray[UInt64],
) -> Unit = "mbt_audio_stream_stats"

///|
/// Return `true` if `libpulse-simple.so.0` (PulseAudio / PipeWire-pulse) can be
/// lazily loaded via `dlopen`.
pub fn is_pulse_available() -> Bool {
  c_audio_is_pulse_available() != 0
}

///|
/// Return `true` if `libasound.so.2` (ALSA) can be lazily loaded via `dlopen`.
pub fn is_alsa_available() -> Bool {
  c_audio_is_alsa_available() != 0
}

///|
/// Open a new native float32 interleaved PCM audio output stream in the
/// `Suspended` state. Call `start()` (or `resume()`) to begin playback.
pub fn AudioOutputStream::open(
  sample_rate~ : Int32 = 48000,
  channels~ : Int32 = 2,
  buffer_frames~ : Int32 = 4096,
  prefer_backend~ : AudioBackend = AudioBackend::Auto,
  allow_null_fallback~ : Bool = true,
  app_name~ : String = "mbt-linux",
  stream_name~ : String = "AudioContext",
) -> AudioOutputStream raise AudioError {
  let raw = c_audio_stream_open(
    sample_rate,
    channels,
    buffer_frames,
    prefer_backend.to_raw(),
    if allow_null_fallback {
      1
    } else {
      0
    },
    app_name,
    stream_name,
  )
  @LinuxRuntime.keep_alive_string(app_name)
  @LinuxRuntime.keep_alive_string(stream_name)
  if c_audio_is_null(raw) != 0 {
    let msg = c_audio_take_last_err()
    raise AudioError(
      message=if msg.is_empty() {
        "failed to open audio output stream"
      } else {
        msg
      },
    )
  }
  let handle = c_audio_assume_stream(raw)
  let i32s : FixedArray[Int32] = [0, 0, 0, 0]
  let u64s : FixedArray[UInt64] = [0UL, 0UL, 0UL, 0UL]
  c_audio_stream_stats(handle, i32s, u64s)
  c_audio_keep_alive(handle)
  { handle, sample_rate, channels, backend: AudioBackend::from_raw(i32s[1]), }
}

///|
/// Configured sample rate in Hz.
pub fn AudioOutputStream::sample_rate(self : AudioOutputStream) -> Int32 {
  self.sample_rate
}

///|
/// Configured interleaved channel count (`1..8`).
pub fn AudioOutputStream::channels(self : AudioOutputStream) -> Int32 {
  self.channels
}

///|
/// Active runtime backend (`PulseAudio`, `Alsa`, or `NullSink`).
pub fn AudioOutputStream::backend(self : AudioOutputStream) -> AudioBackend {
  self.backend
}

///|
/// Snapshot the stream's state, sample-frame clock, latency, and buffer usage
/// in 1 FFI call.
pub fn AudioOutputStream::clock(self : AudioOutputStream) -> AudioClock {
  let i32s : FixedArray[Int32] = [0, 0, 0, 0]
  let u64s : FixedArray[UInt64] = [0UL, 0UL, 0UL, 0UL]
  c_audio_stream_stats(self.handle, i32s, u64s)
  c_audio_keep_alive(self.handle)
  let st = AudioState::from_raw(i32s[0])
  {
    state: st,
    backend: if st == Closed {
      self.backend
    } else {
      AudioBackend::from_raw(i32s[1])
    },
    sample_rate: self.sample_rate,
    channels: self.channels,
    played_frames: u64s[0],
    written_frames: u64s[1],
    buffered_frames: i32s[2],
    capacity_frames: i32s[3],
    underrun_count: u64s[2],
    latency_us: u64s[3],
  }
}

///|
/// Current lifecycle state (`Suspended`, `Running`, or `Closed`).
pub fn AudioOutputStream::state(self : AudioOutputStream) -> AudioState {
  self.clock().state
}

///|
/// Total sample frames rendered/consumed since `start()`.
pub fn AudioOutputStream::played_frames(self : AudioOutputStream) -> UInt64 {
  self.clock().played_frames
}

///|
/// Total sample frames accepted via `push_f32_*`.
pub fn AudioOutputStream::written_frames(self : AudioOutputStream) -> UInt64 {
  self.clock().written_frames
}

///|
/// Frames currently queued in the ring buffer waiting to be played.
pub fn AudioOutputStream::buffered_frames(self : AudioOutputStream) -> Int32 {
  self.clock().buffered_frames
}

///|
/// Free frame slots currently available in the ring buffer.
pub fn AudioOutputStream::available_frames(self : AudioOutputStream) -> Int32 {
  let c = self.clock()
  let avail = c.capacity_frames - c.buffered_frames
  if avail > 0 {
    avail
  } else {
    0
  }
}

///|
/// Current rendered playback position in seconds (`played_frames / sample_rate`).
pub fn AudioOutputStream::current_time_sec(self : AudioOutputStream) -> Double {
  self.clock().current_time_sec()
}

///|
/// Push interleaved float32 PCM samples from a `FixedArray[Float]` into the
/// ring buffer without blocking. Returns the number of **frames** accepted
/// (each frame = `channels` float32 samples), or `-1` if the stream is closed.
pub fn AudioOutputStream::push_f32_samples(
  self : AudioOutputStream,
  samples : FixedArray[Float],
  sample_count~ : Int32 = -1,
) -> Int32 {
  let n = if sample_count < 0 || sample_count > samples.length() {
    samples.length()
  } else {
    sample_count
  }
  if n <= 0 {
    return 0
  }
  let accepted = c_audio_stream_push_f32(self.handle, samples, n)
  c_audio_keep_alive(self.handle)
  accepted
}

///|
/// Push interleaved float32 PCM samples from an `ArrayView[Float]` into the ring
/// buffer. Returns the number of frames accepted, or `-1` if closed.
pub fn AudioOutputStream::push_f32_array(
  self : AudioOutputStream,
  samples : ArrayView[Float],
) -> Int32 {
  if samples.is_empty() {
    return 0
  }
  let arr = FixedArray::makei(samples.length(), fn(i) { samples[i] })
  self.push_f32_samples(arr)
}

///|
/// Zero-copy push of raw little-endian interleaved float32 PCM `Bytes`
/// (`frames * channels * 4` bytes) into the ring buffer. Returns frames accepted.
pub fn AudioOutputStream::push_f32_bytes(
  self : AudioOutputStream,
  pcm_bytes : Bytes,
) -> Int32 {
  if pcm_bytes.length() == 0 {
    return 0
  }
  let accepted = c_audio_stream_push_f32_bytes(self.handle, pcm_bytes)
  c_audio_keep_alive(self.handle)
  @LinuxRuntime.keep_alive_bytes(pcm_bytes)
  accepted
}

///|
/// Start playback (transitions `Suspended -> Running`). Returns `false` if closed.
pub fn AudioOutputStream::start(self : AudioOutputStream) -> Bool {
  let ok = c_audio_stream_set_state(self.handle, 1) != 0
  c_audio_keep_alive(self.handle)
  ok
}

///|
/// Suspend playback (transitions `Running -> Suspended` and flushes hardware buffer).
pub fn AudioOutputStream::suspend(self : AudioOutputStream) -> Bool {
  let ok = c_audio_stream_set_state(self.handle, 0) != 0
  c_audio_keep_alive(self.handle)
  ok
}

///|
/// Resume playback (transitions `Suspended -> Running`).
pub fn AudioOutputStream::resume_(self : AudioOutputStream) -> Bool {
  self.start()
}

///|
/// Discard any queued frames in the ring buffer.
pub fn AudioOutputStream::clear_buffer(self : AudioOutputStream) -> Unit {
  c_audio_stream_clear_buffer(self.handle)
  c_audio_keep_alive(self.handle)
}

///|
/// Stop the playback thread, release native audio handles, and transition to
/// `Closed` (idempotent).
pub fn AudioOutputStream::close(self : AudioOutputStream) -> Unit {
  c_audio_stream_close(self.handle)
  c_audio_keep_alive(self.handle)
}

///|
type InputStreamHandle

///|
/// Managed native float32 interleaved PCM audio capture stream with an internal
/// C ring buffer and dedicated capture thread (PulseAudio / PipeWire-pulse ->
/// ALSA -> NullSink). Automatically closed on GC finalization or via `close`.
pub struct AudioInputStream {
  priv handle : InputStreamHandle
  priv sample_rate : Int32
  priv channels : Int32
  priv backend : AudioBackend
}

///|
#borrow(p)
extern "C" fn c_audio_input_assume_stream(
  p : NullableStreamHandle,
) -> InputStreamHandle = "mbt_audio_input_assume_stream"

///|
#borrow(h)
extern "C" fn c_audio_input_keep_alive(h : InputStreamHandle) -> Unit = "mbt_audio_input_keep_alive"

///|
#borrow(app_name, stream_name)
extern "C" fn c_audio_input_open(
  sample_rate : Int32,
  channels : Int32,
  buffer_frames : Int32,
  prefer_backend : Int32,
  allow_null_fallback : Int32,
  app_name : String,
  stream_name : String,
) -> NullableStreamHandle = "mbt_audio_input_open"

///|
#borrow(h, out_samples)
extern "C" fn c_audio_input_pull_f32(
  h : InputStreamHandle,
  out_samples : FixedArray[Float],
  max_sample_count : Int32,
) -> Int32 = "mbt_audio_input_pull_f32"

///|
#borrow(h, samples)
extern "C" fn c_audio_input_inject_f32(
  h : InputStreamHandle,
  samples : FixedArray[Float],
  sample_count : Int32,
) -> Int32 = "mbt_audio_input_inject_f32"

///|
#borrow(h)
extern "C" fn c_audio_input_set_state(
  h : InputStreamHandle,
  state : Int32,
) -> Int32 = "mbt_audio_input_set_state"

///|
#borrow(h)
extern "C" fn c_audio_input_clear_buffer(h : InputStreamHandle) -> Unit = "mbt_audio_input_clear_buffer"

///|
#borrow(h)
extern "C" fn c_audio_input_close(h : InputStreamHandle) -> Unit = "mbt_audio_input_close"

///|
#borrow(h, out_i32, out_u64)
extern "C" fn c_audio_input_stats(
  h : InputStreamHandle,
  out_i32 : FixedArray[Int32],
  out_u64 : FixedArray[UInt64],
) -> Unit = "mbt_audio_input_stats"

///|
/// Open a new native float32 interleaved PCM audio capture stream in the
/// `Suspended` state. Call `start()` to begin microphone capture.
pub fn AudioInputStream::open(
  sample_rate~ : Int32 = 48000,
  channels~ : Int32 = 1,
  buffer_frames~ : Int32 = 4096,
  prefer_backend~ : AudioBackend = AudioBackend::Auto,
  allow_null_fallback~ : Bool = true,
  app_name~ : String = "mbt-linux",
  stream_name~ : String = "AudioInput",
) -> AudioInputStream raise AudioError {
  let raw = c_audio_input_open(
    sample_rate,
    channels,
    buffer_frames,
    prefer_backend.to_raw(),
    if allow_null_fallback {
      1
    } else {
      0
    },
    app_name,
    stream_name,
  )
  @LinuxRuntime.keep_alive_string(app_name)
  @LinuxRuntime.keep_alive_string(stream_name)
  if c_audio_is_null(raw) != 0 {
    let msg = c_audio_take_last_err()
    raise AudioError(
      message=if msg.is_empty() {
        "failed to open audio input stream"
      } else {
        msg
      },
    )
  }
  let handle = c_audio_input_assume_stream(raw)
  let i32s : FixedArray[Int32] = [0, 0, 0, 0]
  let u64s : FixedArray[UInt64] = [0UL, 0UL]
  c_audio_input_stats(handle, i32s, u64s)
  c_audio_input_keep_alive(handle)
  { handle, sample_rate, channels, backend: AudioBackend::from_raw(i32s[1]), }
}

///|
pub fn AudioInputStream::sample_rate(self : AudioInputStream) -> Int32 {
  self.sample_rate
}

///|
pub fn AudioInputStream::channels(self : AudioInputStream) -> Int32 {
  self.channels
}

///|
pub fn AudioInputStream::backend(self : AudioInputStream) -> AudioBackend {
  self.backend
}

///|
pub fn AudioInputStream::state(self : AudioInputStream) -> AudioState {
  let i32s : FixedArray[Int32] = [0, 0, 0, 0]
  let u64s : FixedArray[UInt64] = [0UL, 0UL]
  c_audio_input_stats(self.handle, i32s, u64s)
  c_audio_input_keep_alive(self.handle)
  AudioState::from_raw(i32s[0])
}

///|
/// Frames currently buffered in the capture ring waiting to be pulled.
pub fn AudioInputStream::available_frames(self : AudioInputStream) -> Int32 {
  let i32s : FixedArray[Int32] = [0, 0, 0, 0]
  let u64s : FixedArray[UInt64] = [0UL, 0UL]
  c_audio_input_stats(self.handle, i32s, u64s)
  c_audio_input_keep_alive(self.handle)
  i32s[2]
}

///|
pub fn AudioInputStream::captured_frames(self : AudioInputStream) -> UInt64 {
  let i32s : FixedArray[Int32] = [0, 0, 0, 0]
  let u64s : FixedArray[UInt64] = [0UL, 0UL]
  c_audio_input_stats(self.handle, i32s, u64s)
  c_audio_input_keep_alive(self.handle)
  u64s[0]
}

///|
pub fn AudioInputStream::overrun_count(self : AudioInputStream) -> UInt64 {
  let i32s : FixedArray[Int32] = [0, 0, 0, 0]
  let u64s : FixedArray[UInt64] = [0UL, 0UL]
  c_audio_input_stats(self.handle, i32s, u64s)
  c_audio_input_keep_alive(self.handle)
  u64s[1]
}

///|
/// Pull captured interleaved float32 PCM samples from the ring buffer without
/// blocking. Returns the number of **frames** pulled, or `-1` if closed.
pub fn AudioInputStream::pull_f32_samples(
  self : AudioInputStream,
  out : FixedArray[Float],
  max_samples~ : Int32 = -1,
) -> Int32 {
  let n = if max_samples < 0 || max_samples > out.length() {
    out.length()
  } else {
    max_samples
  }
  if n <= 0 {
    return 0
  }
  let frames = c_audio_input_pull_f32(self.handle, out, n)
  c_audio_input_keep_alive(self.handle)
  frames
}

///|
/// Inject interleaved float32 PCM test samples directly into the capture ring
/// (useful for deterministic headless / NullSink microphone tests).
pub fn AudioInputStream::inject_test_samples(
  self : AudioInputStream,
  samples : FixedArray[Float],
  sample_count~ : Int32 = -1,
) -> Int32 {
  let n = if sample_count < 0 || sample_count > samples.length() {
    samples.length()
  } else {
    sample_count
  }
  if n <= 0 {
    return 0
  }
  let frames = c_audio_input_inject_f32(self.handle, samples, n)
  c_audio_input_keep_alive(self.handle)
  frames
}

///|
pub fn AudioInputStream::start(self : AudioInputStream) -> Bool {
  let ok = c_audio_input_set_state(self.handle, 1) != 0
  c_audio_input_keep_alive(self.handle)
  ok
}

///|
pub fn AudioInputStream::suspend(self : AudioInputStream) -> Bool {
  let ok = c_audio_input_set_state(self.handle, 0) != 0
  c_audio_input_keep_alive(self.handle)
  ok
}

///|
pub fn AudioInputStream::resume_(self : AudioInputStream) -> Bool {
  self.start()
}

///|
pub fn AudioInputStream::clear_buffer(self : AudioInputStream) -> Unit {
  c_audio_input_clear_buffer(self.handle)
  c_audio_input_keep_alive(self.handle)
}

///|
pub fn AudioInputStream::close(self : AudioInputStream) -> Unit {
  c_audio_input_close(self.handle)
  c_audio_input_keep_alive(self.handle)
}

///|
/// Decoded interleaved float32 PCM audio buffer.
#derive(Eq, Debug)
pub(all) struct DecodedAudio {
  sample_rate : Int32
  channels : Int32
  frames : Int32
  samples : FixedArray[Float]
}

///|
pub extend DecodedAudio with Eq::{equal, not_equal}

///|
pub extend DecodedAudio with @debug.Debug::{to_repr}

///|
extern "C" fn c_audio_is_gstreamer_available() -> Int32 = "mbt_audio_is_gstreamer_available"

///|
#borrow(data, out_meta)
extern "C" fn c_audio_decode_bytes(
  data : Bytes,
  offset : Int32,
  len : Int32,
  out_meta : FixedArray[Int32],
) -> FixedArray[Float] = "mbt_audio_decode_bytes"

///|
/// Return `true` if `libgstreamer-1.0.so.0` and `libgstapp-1.0.so.0` can be
/// lazily loaded via `dlopen` for compressed audio decoding.
pub fn is_gstreamer_available() -> Bool {
  c_audio_is_gstreamer_available() != 0
}

///|
/// Decode encoded audio bytes (WAV via built-in C parser on all hosts; MP3,
/// AAC, M4A, FLAC, OGG, Opus, etc. via lazy-`dlopen` GStreamer 1.0 on Linux)
/// into interleaved float32 PCM samples.
pub fn decode_audio_bytes(data : BytesView) -> DecodedAudio raise AudioError {
  let backing = data.data()
  let meta : FixedArray[Int32] = [0, 0, 0, 0]
  let samples = c_audio_decode_bytes(
    backing,
    data.start_offset(),
    data.length(),
    meta,
  )
  @LinuxRuntime.keep_alive_bytes(backing)
  if meta[3] == 0 {
    let msg = c_audio_take_last_err()
    raise AudioError(
      message=if msg.is_empty() { "failed to decode audio bytes" } else { msg },
    )
  }
  { sample_rate: meta[0], channels: meta[1], frames: meta[2], samples, }
}
