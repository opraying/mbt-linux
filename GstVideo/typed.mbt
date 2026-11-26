///|
/// - **Overlay**: c-procedural
///
/// Hand-written GStreamer video frame & info helpers (`LNX-08`, never overwritten by `LinuxTools`).

///|
#borrow(info, out6)
extern "C" fn c_gst_video_info_metrics(
  info : @LinuxRuntime.BoxedHandle,
  out6 : FixedArray[Int32],
) -> Unit = "mbt_gst_video_info_metrics"

///|
#borrow(buf, info, out_meta)
extern "C" fn c_gst_video_frame_map_read(
  buf : @LinuxRuntime.BoxedHandle,
  info : @LinuxRuntime.BoxedHandle,
  out_meta : FixedArray[Int32],
) -> Bytes = "mbt_gst_video_frame_map_read"

///|
/// Pixel payload and geometry copied from a mapped `GstVideoFrame`.
pub(all) struct MappedVideoFrame {
  format : VideoFormat
  width : Int32
  height : Int32
  strides : Array[Int32]
  data : Bytes
}

///|
/// Configured video width in pixels.
pub fn VideoInfo::width(self : VideoInfo) -> Int32 {
  let out : FixedArray[Int32] = [0, 0, 0, 0, 0, 0]
  let h = self.as_boxed()
  c_gst_video_info_metrics(h, out)
  @LinuxRuntime.keep_alive_boxed(h)
  out[1]
}

///|
/// Configured video height in pixels.
pub fn VideoInfo::height(self : VideoInfo) -> Int32 {
  let out : FixedArray[Int32] = [0, 0, 0, 0, 0, 0]
  let h = self.as_boxed()
  c_gst_video_info_metrics(h, out)
  @LinuxRuntime.keep_alive_boxed(h)
  out[2]
}

///|
/// Configured `VideoFormat`.
pub fn VideoInfo::format(self : VideoInfo) -> VideoFormat {
  let out : FixedArray[Int32] = [0, 0, 0, 0, 0, 0]
  let h = self.as_boxed()
  c_gst_video_info_metrics(h, out)
  @LinuxRuntime.keep_alive_boxed(h)
  VideoFormat::from_raw(out[0])
}

///|
/// Plane strides `[s0, s1, s2]` in bytes.
pub fn VideoInfo::strides(self : VideoInfo) -> Array[Int32] {
  let out : FixedArray[Int32] = [0, 0, 0, 0, 0, 0]
  let h = self.as_boxed()
  c_gst_video_info_metrics(h, out)
  @LinuxRuntime.keep_alive_boxed(h)
  [out[3], out[4], out[5]]
}

///|
/// Map `buffer` as a read-only `VideoFrame` described by `info`, copy its
/// pixel payload and dimensions, and immediately unmap.
pub fn VideoFrame::map_read(
  buffer : @Gst.Buffer,
  info : VideoInfo,
) -> MappedVideoFrame? {
  let bh = buffer.as_boxed()
  let ih = info.as_boxed()
  let meta : FixedArray[Int32] = [0, 0, 0, 0, 0, 0, 0]
  let data = c_gst_video_frame_map_read(bh, ih, meta)
  @LinuxRuntime.keep_alive_boxed(bh)
  @LinuxRuntime.keep_alive_boxed(ih)
  if meta[0] == 0 {
    None
  } else {
    Some({
      format: VideoFormat::from_raw(meta[1]),
      width: meta[2],
      height: meta[3],
      strides: [meta[4], meta[5], meta[6]],
      data,
    })
  }
}
