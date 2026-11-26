///|
/// - **Overlay**: c-procedural
///
/// C-accelerated batched 2D draw command-list encoder/replayer and direct
/// zero-copy RGBA8/BGRA8 -> Cairo ARGB32 surface upload helpers.

///|
#borrow(surface, pixels)
extern "C" fn c_cairo_surface_upload_rgba8(
  surface : @LinuxRuntime.BoxedHandle,
  pixels : Bytes,
  width : Int32,
  height : Int32,
  src_stride : Int32,
  premultiplied : Int32,
) -> Int32 = "mbt_cairo_surface_upload_rgba8"

///|
#borrow(surface, pixels)
extern "C" fn c_cairo_surface_upload_bgra8(
  surface : @LinuxRuntime.BoxedHandle,
  pixels : Bytes,
  width : Int32,
  height : Int32,
  src_stride : Int32,
  premultiplied : Int32,
) -> Int32 = "mbt_cairo_surface_upload_bgra8"

///|
#borrow(pixels)
extern "C" fn c_cairo_surface_from_pixels(
  pixels : Bytes,
  width : Int32,
  height : Int32,
  src_stride : Int32,
  is_bgra : Int32,
  premultiplied : Int32,
) -> @LinuxRuntime.BoxedHandle = "mbt_cairo_surface_from_pixels"

///|
#borrow(cr, cmds)
extern "C" fn c_cairo_replay_draw_commands(
  cr : @LinuxRuntime.BoxedHandle,
  cmds : Bytes,
) -> Int32 = "mbt_cairo_replay_draw_commands"

///|
/// Upload straight or premultiplied `RGBA8` (`[R, G, B, A]`) pixel bytes
/// directly into `self` (an `ARGB32` Cairo image surface) in 1 C pass without
/// allocating an intermediate MoonBit buffer. Returns bytes written to `self`.
pub fn Surface::upload_rgba8(
  self : Surface,
  rgba : Bytes,
  width : Int32,
  height : Int32,
  src_stride~ : Int32 = 0,
  premultiplied~ : Bool = false,
) -> Int32 {
  let h = self.as_boxed()
  let n = c_cairo_surface_upload_rgba8(
    h,
    rgba,
    width,
    height,
    src_stride,
    if premultiplied {
      1
    } else {
      0
    },
  )
  @LinuxRuntime.keep_alive_boxed(h)
  @LinuxRuntime.keep_alive_bytes(rgba)
  n
}

///|
/// Upload premultiplied or straight `BGRA8` (`[B, G, R, A]`) pixel bytes
/// directly into `self` (an `ARGB32` Cairo image surface) in 1 C pass.
/// When `premultiplied=true` and strides match, performs a direct `memcpy`.
pub fn Surface::upload_bgra8(
  self : Surface,
  bgra : Bytes,
  width : Int32,
  height : Int32,
  src_stride~ : Int32 = 0,
  premultiplied~ : Bool = true,
) -> Int32 {
  let h = self.as_boxed()
  let n = c_cairo_surface_upload_bgra8(
    h,
    bgra,
    width,
    height,
    src_stride,
    if premultiplied {
      1
    } else {
      0
    },
  )
  @LinuxRuntime.keep_alive_boxed(h)
  @LinuxRuntime.keep_alive_bytes(bgra)
  n
}

///|
/// Create a new `ARGB32` Cairo image surface directly from `RGBA8` pixel bytes
/// in 1 FFI call (converting straight RGBA8 -> premultiplied native ARGB32 in C).
pub fn Surface::from_rgba8(
  rgba : Bytes,
  width : Int32,
  height : Int32,
  src_stride~ : Int32 = 0,
  premultiplied~ : Bool = false,
) -> Surface {
  let h = c_cairo_surface_from_pixels(
    rgba,
    width,
    height,
    src_stride,
    0,
    if premultiplied {
      1
    } else {
      0
    },
  )
  @LinuxRuntime.keep_alive_bytes(rgba)
  Surface::from_boxed(h)
}

///|
/// Create a new `ARGB32` Cairo image surface directly from `BGRA8` pixel bytes
/// in 1 FFI call.
pub fn Surface::from_bgra8(
  bgra : Bytes,
  width : Int32,
  height : Int32,
  src_stride~ : Int32 = 0,
  premultiplied~ : Bool = true,
) -> Surface {
  let h = c_cairo_surface_from_pixels(
    bgra,
    width,
    height,
    src_stride,
    1,
    if premultiplied {
      1
    } else {
      0
    },
  )
  @LinuxRuntime.keep_alive_bytes(bgra)
  Surface::from_boxed(h)
}

///|
/// Color stop for linear gradient batched commands.
#derive(Eq, Debug)
pub(all) struct GradientStop {
  offset : Double
  r : Double
  g : Double
  b : Double
  a : Double
}

///|
pub extend GradientStop with Eq::{equal, not_equal}

///|
pub extend GradientStop with @debug.Debug::{to_repr}

///|
/// Construct a `GradientStop`.
pub fn GradientStop::new(
  offset : Double,
  r : Double,
  g : Double,
  b : Double,
  a~ : Double = 1.0,
) -> GradientStop {
  { offset, r, g, b, a, }
}

///|
/// Flat little-endian binary 2D draw command buffer replayed in 1 FFI call via
/// `Context::replay_draw_commands` / `Context::replay_batch`.
pub struct DrawCommandList {
  priv buf : Array[Byte]
  priv mut count : Int32
}

///|
const OP_SAVE : Byte = b'\x01'

///|
const OP_RESTORE : Byte = b'\x02'

///|
const OP_CLIP_RECT : Byte = b'\x03'

///|
const OP_RESET_CLIP : Byte = b'\x04'

///|
const OP_TRANSLATE : Byte = b'\x05'

///|
const OP_SCALE : Byte = b'\x06'

///|
const OP_ROTATE : Byte = b'\x07'

///|
const OP_FILL_RECT : Byte = b'\x10'

///|
const OP_STROKE_RECT : Byte = b'\x11'

///|
const OP_FILL_ROUNDED_RECT : Byte = b'\x12'

///|
const OP_STROKE_ROUNDED_RECT : Byte = b'\x13'

///|
const OP_LINE : Byte = b'\x14'

///|
const OP_FILL_ARC : Byte = b'\x15'

///|
const OP_STROKE_ARC : Byte = b'\x16'

///|
const OP_PUSH_GROUP : Byte = b'\x17'

///|
const OP_POP_GROUP_ALPHA : Byte = b'\x18'

///|
const OP_SET_OPERATOR : Byte = b'\x19'

///|
const OP_FILL_LINEAR_GRADIENT_RECT : Byte = b'\x1A'

///|
const OP_BLIT_PIXELS : Byte = b'\x1B'

///|
const OP_SET_LINE_CAP_JOIN : Byte = b'\x1C'

///|
const TWO_PI : Double = 6.283185307179586

///|
fn push_u32_le(buf : Array[Byte], v : UInt32) -> Unit {
  buf.push((v & 0xFFU).to_byte())
  buf.push(((v >> 8) & 0xFFU).to_byte())
  buf.push(((v >> 16) & 0xFFU).to_byte())
  buf.push(((v >> 24) & 0xFFU).to_byte())
}

///|
fn push_i32_le(buf : Array[Byte], v : Int32) -> Unit {
  push_u32_le(buf, v.reinterpret_as_uint())
}

///|
fn push_f64_le(buf : Array[Byte], v : Double) -> Unit {
  let bits = v.reinterpret_as_uint64()
  buf.push((bits & 0xFFUL).to_byte())
  buf.push(((bits >> 8) & 0xFFUL).to_byte())
  buf.push(((bits >> 16) & 0xFFUL).to_byte())
  buf.push(((bits >> 24) & 0xFFUL).to_byte())
  buf.push(((bits >> 32) & 0xFFUL).to_byte())
  buf.push(((bits >> 40) & 0xFFUL).to_byte())
  buf.push(((bits >> 48) & 0xFFUL).to_byte())
  buf.push(((bits >> 56) & 0xFFUL).to_byte())
}

///|
/// Create an empty `DrawCommandList` with optional initial byte capacity.
pub fn DrawCommandList::new(capacity~ : Int32 = 256) -> DrawCommandList {
  let cap = if capacity > 0 { capacity } else { 0 }
  { buf: Array(capacity=cap), count: 0, }
}

///|
/// Reset `self` for reuse across frames without reallocating its backing array.
pub fn DrawCommandList::clear(self : DrawCommandList) -> Unit {
  self.buf.clear()
  self.count = 0
}

///|
/// Current encoded byte length.
pub fn DrawCommandList::byte_length(self : DrawCommandList) -> Int32 {
  self.buf.length()
}

///|
/// Number of draw commands encoded into `self`.
pub fn DrawCommandList::command_count(self : DrawCommandList) -> Int32 {
  self.count
}

///|
/// Snapshot the encoded command list into an immutable `Bytes` buffer.
pub fn DrawCommandList::to_bytes(self : DrawCommandList) -> Bytes {
  Bytes::from_array(self.buf)
}

///|
/// Push `cairo_save`.
pub fn DrawCommandList::save(self : DrawCommandList) -> Unit {
  self.buf.push(OP_SAVE)
  self.count += 1
}

///|
/// Push `cairo_restore`.
pub fn DrawCommandList::restore(self : DrawCommandList) -> Unit {
  self.buf.push(OP_RESTORE)
  self.count += 1
}

///|
/// Push a rectangular clip (`cairo_rectangle` + `cairo_clip`).
pub fn DrawCommandList::clip_rect(
  self : DrawCommandList,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
) -> Unit {
  self.buf.push(OP_CLIP_RECT)
  push_f64_le(self.buf, x)
  push_f64_le(self.buf, y)
  push_f64_le(self.buf, w)
  push_f64_le(self.buf, h)
  self.count += 1
}

///|
/// Push `cairo_reset_clip`.
pub fn DrawCommandList::reset_clip(self : DrawCommandList) -> Unit {
  self.buf.push(OP_RESET_CLIP)
  self.count += 1
}

///|
/// Push `cairo_translate`.
pub fn DrawCommandList::translate(
  self : DrawCommandList,
  tx : Double,
  ty : Double,
) -> Unit {
  self.buf.push(OP_TRANSLATE)
  push_f64_le(self.buf, tx)
  push_f64_le(self.buf, ty)
  self.count += 1
}

///|
/// Push `cairo_scale`.
pub fn DrawCommandList::scale(
  self : DrawCommandList,
  sx : Double,
  sy : Double,
) -> Unit {
  self.buf.push(OP_SCALE)
  push_f64_le(self.buf, sx)
  push_f64_le(self.buf, sy)
  self.count += 1
}

///|
/// Push `cairo_rotate`.
pub fn DrawCommandList::rotate(self : DrawCommandList, angle : Double) -> Unit {
  self.buf.push(OP_ROTATE)
  push_f64_le(self.buf, angle)
  self.count += 1
}

///|
/// Push `cairo_set_operator`.
pub fn DrawCommandList::set_operator(
  self : DrawCommandList,
  op : Operator,
) -> Unit {
  self.buf.push(OP_SET_OPERATOR)
  push_i32_le(self.buf, op.to_raw())
  self.count += 1
}

///|
/// Push `cairo_set_line_cap` + `cairo_set_line_join`.
pub fn DrawCommandList::set_line_cap_join(
  self : DrawCommandList,
  cap : LineCap,
  join : LineJoin,
) -> Unit {
  self.buf.push(OP_SET_LINE_CAP_JOIN)
  push_i32_le(self.buf, cap.to_raw())
  push_i32_le(self.buf, join.to_raw())
  self.count += 1
}

///|
/// Push a filled rectangle.
pub fn DrawCommandList::fill_rect(
  self : DrawCommandList,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  r : Double,
  g : Double,
  b : Double,
  a~ : Double = 1.0,
) -> Unit {
  self.buf.push(OP_FILL_RECT)
  push_f64_le(self.buf, x)
  push_f64_le(self.buf, y)
  push_f64_le(self.buf, w)
  push_f64_le(self.buf, h)
  push_f64_le(self.buf, r)
  push_f64_le(self.buf, g)
  push_f64_le(self.buf, b)
  push_f64_le(self.buf, a)
  self.count += 1
}

///|
/// Push a stroked rectangle.
pub fn DrawCommandList::stroke_rect(
  self : DrawCommandList,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  line_width : Double,
  r : Double,
  g : Double,
  b : Double,
  a~ : Double = 1.0,
) -> Unit {
  self.buf.push(OP_STROKE_RECT)
  push_f64_le(self.buf, x)
  push_f64_le(self.buf, y)
  push_f64_le(self.buf, w)
  push_f64_le(self.buf, h)
  push_f64_le(self.buf, line_width)
  push_f64_le(self.buf, r)
  push_f64_le(self.buf, g)
  push_f64_le(self.buf, b)
  push_f64_le(self.buf, a)
  self.count += 1
}

///|
/// Push a filled rounded rectangle.
pub fn DrawCommandList::fill_rounded_rect(
  self : DrawCommandList,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  radius : Double,
  r : Double,
  g : Double,
  b : Double,
  a~ : Double = 1.0,
) -> Unit {
  self.buf.push(OP_FILL_ROUNDED_RECT)
  push_f64_le(self.buf, x)
  push_f64_le(self.buf, y)
  push_f64_le(self.buf, w)
  push_f64_le(self.buf, h)
  push_f64_le(self.buf, radius)
  push_f64_le(self.buf, r)
  push_f64_le(self.buf, g)
  push_f64_le(self.buf, b)
  push_f64_le(self.buf, a)
  self.count += 1
}

///|
/// Push a stroked rounded rectangle.
pub fn DrawCommandList::stroke_rounded_rect(
  self : DrawCommandList,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  radius : Double,
  line_width : Double,
  r : Double,
  g : Double,
  b : Double,
  a~ : Double = 1.0,
) -> Unit {
  self.buf.push(OP_STROKE_ROUNDED_RECT)
  push_f64_le(self.buf, x)
  push_f64_le(self.buf, y)
  push_f64_le(self.buf, w)
  push_f64_le(self.buf, h)
  push_f64_le(self.buf, radius)
  push_f64_le(self.buf, line_width)
  push_f64_le(self.buf, r)
  push_f64_le(self.buf, g)
  push_f64_le(self.buf, b)
  push_f64_le(self.buf, a)
  self.count += 1
}

///|
/// Push a stroked line segment `(x1, y1) -> (x2, y2)`.
pub fn DrawCommandList::line(
  self : DrawCommandList,
  x1 : Double,
  y1 : Double,
  x2 : Double,
  y2 : Double,
  line_width : Double,
  r : Double,
  g : Double,
  b : Double,
  a~ : Double = 1.0,
) -> Unit {
  self.buf.push(OP_LINE)
  push_f64_le(self.buf, x1)
  push_f64_le(self.buf, y1)
  push_f64_le(self.buf, x2)
  push_f64_le(self.buf, y2)
  push_f64_le(self.buf, line_width)
  push_f64_le(self.buf, r)
  push_f64_le(self.buf, g)
  push_f64_le(self.buf, b)
  push_f64_le(self.buf, a)
  self.count += 1
}

///|
/// Push a filled circular arc.
pub fn DrawCommandList::fill_arc(
  self : DrawCommandList,
  cx : Double,
  cy : Double,
  radius : Double,
  angle1 : Double,
  angle2 : Double,
  r : Double,
  g : Double,
  b : Double,
  a~ : Double = 1.0,
) -> Unit {
  self.buf.push(OP_FILL_ARC)
  push_f64_le(self.buf, cx)
  push_f64_le(self.buf, cy)
  push_f64_le(self.buf, radius)
  push_f64_le(self.buf, angle1)
  push_f64_le(self.buf, angle2)
  push_f64_le(self.buf, r)
  push_f64_le(self.buf, g)
  push_f64_le(self.buf, b)
  push_f64_le(self.buf, a)
  self.count += 1
}

///|
/// Push a stroked circular arc.
pub fn DrawCommandList::stroke_arc(
  self : DrawCommandList,
  cx : Double,
  cy : Double,
  radius : Double,
  angle1 : Double,
  angle2 : Double,
  line_width : Double,
  r : Double,
  g : Double,
  b : Double,
  a~ : Double = 1.0,
) -> Unit {
  self.buf.push(OP_STROKE_ARC)
  push_f64_le(self.buf, cx)
  push_f64_le(self.buf, cy)
  push_f64_le(self.buf, radius)
  push_f64_le(self.buf, angle1)
  push_f64_le(self.buf, angle2)
  push_f64_le(self.buf, line_width)
  push_f64_le(self.buf, r)
  push_f64_le(self.buf, g)
  push_f64_le(self.buf, b)
  push_f64_le(self.buf, a)
  self.count += 1
}

///|
/// Push a filled circle.
pub fn DrawCommandList::fill_circle(
  self : DrawCommandList,
  cx : Double,
  cy : Double,
  radius : Double,
  r : Double,
  g : Double,
  b : Double,
  a~ : Double = 1.0,
) -> Unit {
  self.fill_arc(cx, cy, radius, 0.0, TWO_PI, r, g, b, a~)
}

///|
/// Push a stroked circle.
pub fn DrawCommandList::stroke_circle(
  self : DrawCommandList,
  cx : Double,
  cy : Double,
  radius : Double,
  line_width : Double,
  r : Double,
  g : Double,
  b : Double,
  a~ : Double = 1.0,
) -> Unit {
  self.stroke_arc(cx, cy, radius, 0.0, TWO_PI, line_width, r, g, b, a~)
}

///|
/// Begin an offscreen alpha group (`cairo_push_group`). Pair with `pop_alpha_group`.
pub fn DrawCommandList::push_alpha_group(self : DrawCommandList) -> Unit {
  self.buf.push(OP_PUSH_GROUP)
  self.count += 1
}

///|
/// Composite the active offscreen group with `alpha` (`cairo_pop_group_to_source`
/// + `cairo_paint_with_alpha`).
pub fn DrawCommandList::pop_alpha_group(
  self : DrawCommandList,
  alpha : Double,
) -> Unit {
  self.buf.push(OP_POP_GROUP_ALPHA)
  push_f64_le(self.buf, alpha)
  self.count += 1
}

///|
/// Push a rectangle (or rounded rectangle when `radius > 0.0`) filled with a
/// linear gradient from `(gx0, gy0)` to `(gx1, gy1)`.
pub fn DrawCommandList::fill_linear_gradient_rect(
  self : DrawCommandList,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  gx0 : Double,
  gy0 : Double,
  gx1 : Double,
  gy1 : Double,
  stops : ArrayView[GradientStop],
  radius~ : Double = 0.0,
) -> Unit {
  self.buf.push(OP_FILL_LINEAR_GRADIENT_RECT)
  push_f64_le(self.buf, x)
  push_f64_le(self.buf, y)
  push_f64_le(self.buf, w)
  push_f64_le(self.buf, h)
  push_f64_le(self.buf, radius)
  push_f64_le(self.buf, gx0)
  push_f64_le(self.buf, gy0)
  push_f64_le(self.buf, gx1)
  push_f64_le(self.buf, gy1)
  push_u32_le(self.buf, stops.length().reinterpret_as_uint())
  for stop in stops {
    push_f64_le(self.buf, stop.offset)
    push_f64_le(self.buf, stop.r)
    push_f64_le(self.buf, stop.g)
    push_f64_le(self.buf, stop.b)
    push_f64_le(self.buf, stop.a)
  }
  self.count += 1
}

///|
fn DrawCommandList::push_blit_pixels(
  self : DrawCommandList,
  dx : Double,
  dy : Double,
  dw : Double,
  dh : Double,
  src_width : Int32,
  src_height : Int32,
  pixels : Bytes,
  src_stride : Int32,
  alpha : Double,
  is_bgra : Bool,
  premultiplied : Bool,
) -> Unit {
  let mut flags = 0U
  if is_bgra {
    flags = flags | 1U
  }
  if premultiplied {
    flags = flags | 2U
  }
  self.buf.push(OP_BLIT_PIXELS)
  push_f64_le(self.buf, dx)
  push_f64_le(self.buf, dy)
  push_f64_le(self.buf, dw)
  push_f64_le(self.buf, dh)
  push_f64_le(self.buf, alpha)
  push_i32_le(self.buf, src_width)
  push_i32_le(self.buf, src_height)
  push_i32_le(self.buf, src_stride)
  push_u32_le(self.buf, flags)
  let n = pixels.length()
  push_u32_le(self.buf, n.reinterpret_as_uint())
  for i in 0..<n {
    self.buf.push(pixels[i])
  }
  self.count += 1
}

///|
/// Push an `RGBA8` image blit command onto destination rect `(dx, dy, dw, dh)`.
pub fn DrawCommandList::blit_rgba8(
  self : DrawCommandList,
  dx : Double,
  dy : Double,
  dw : Double,
  dh : Double,
  src_width : Int32,
  src_height : Int32,
  rgba : Bytes,
  src_stride~ : Int32 = 0,
  alpha~ : Double = 1.0,
  premultiplied~ : Bool = false,
) -> Unit {
  self.push_blit_pixels(
    dx, dy, dw, dh, src_width, src_height, rgba, src_stride, alpha, false, premultiplied,
  )
}

///|
/// Push a `BGRA8` image blit command onto destination rect `(dx, dy, dw, dh)`.
pub fn DrawCommandList::blit_bgra8(
  self : DrawCommandList,
  dx : Double,
  dy : Double,
  dw : Double,
  dh : Double,
  src_width : Int32,
  src_height : Int32,
  bgra : Bytes,
  src_stride~ : Int32 = 0,
  alpha~ : Double = 1.0,
  premultiplied~ : Bool = true,
) -> Unit {
  self.push_blit_pixels(
    dx, dy, dw, dh, src_width, src_height, bgra, src_stride, alpha, true, premultiplied,
  )
}

///|
/// Replay a flat binary `Bytes` draw command list encoded by `DrawCommandList`
/// in **1 FFI call**. Returns the number of commands executed, or `-1` on an
/// invalid or truncated buffer.
pub fn Context::replay_draw_commands(self : Context, data : Bytes) -> Int32 {
  let h = self.as_boxed()
  let executed = c_cairo_replay_draw_commands(h, data)
  @LinuxRuntime.keep_alive_boxed(h)
  @LinuxRuntime.keep_alive_bytes(data)
  executed
}

///|
/// Replay a `DrawCommandList` onto `self` in 1 FFI call.
pub fn Context::replay_batch(self : Context, batch : DrawCommandList) -> Int32 {
  self.replay_draw_commands(batch.to_bytes())
}
