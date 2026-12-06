///|
/// - **Overlay**: c-procedural
///
/// Hand-written Cairo 2D drawing methods on `Cairo.Context` (never overwritten
/// by `LinuxTools`). Since `cairo-1.0.gir` omits procedural drawing methods,
/// these bind directly to `libcairo.so.2` via `cairo_draw.c`.

///|
#borrow(cr)
extern "C" fn c_cairo_save(cr : @LinuxRuntime.BoxedHandle) -> Unit = "mbt_cairo_draw_save"

///|
#borrow(cr)
extern "C" fn c_cairo_restore(cr : @LinuxRuntime.BoxedHandle) -> Unit = "mbt_cairo_draw_restore"

///|
#borrow(cr)
extern "C" fn c_cairo_set_source_rgb(
  cr : @LinuxRuntime.BoxedHandle,
  r : Double,
  g : Double,
  b : Double,
) -> Unit = "mbt_cairo_draw_set_source_rgb"

///|
#borrow(cr)
extern "C" fn c_cairo_set_source_rgba(
  cr : @LinuxRuntime.BoxedHandle,
  r : Double,
  g : Double,
  b : Double,
  a : Double,
) -> Unit = "mbt_cairo_draw_set_source_rgba"

///|
#borrow(cr)
extern "C" fn c_cairo_set_line_width(
  cr : @LinuxRuntime.BoxedHandle,
  w : Double,
) -> Unit = "mbt_cairo_draw_set_line_width"

///|
#borrow(cr)
extern "C" fn c_cairo_move_to(
  cr : @LinuxRuntime.BoxedHandle,
  x : Double,
  y : Double,
) -> Unit = "mbt_cairo_draw_move_to"

///|
#borrow(cr)
extern "C" fn c_cairo_line_to(
  cr : @LinuxRuntime.BoxedHandle,
  x : Double,
  y : Double,
) -> Unit = "mbt_cairo_draw_line_to"

///|
#borrow(cr)
extern "C" fn c_cairo_rectangle(
  cr : @LinuxRuntime.BoxedHandle,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
) -> Unit = "mbt_cairo_draw_rectangle"

///|
#borrow(cr)
extern "C" fn c_cairo_arc(
  cr : @LinuxRuntime.BoxedHandle,
  xc : Double,
  yc : Double,
  radius : Double,
  angle1 : Double,
  angle2 : Double,
) -> Unit = "mbt_cairo_draw_arc"

///|
#borrow(cr)
extern "C" fn c_cairo_new_path(cr : @LinuxRuntime.BoxedHandle) -> Unit = "mbt_cairo_draw_new_path"

///|
#borrow(cr)
extern "C" fn c_cairo_new_sub_path(cr : @LinuxRuntime.BoxedHandle) -> Unit = "mbt_cairo_draw_new_sub_path"

///|
#borrow(cr)
extern "C" fn c_cairo_close_path(cr : @LinuxRuntime.BoxedHandle) -> Unit = "mbt_cairo_draw_close_path"

///|
#borrow(cr)
extern "C" fn c_cairo_fill(cr : @LinuxRuntime.BoxedHandle) -> Unit = "mbt_cairo_draw_fill"

///|
#borrow(cr)
extern "C" fn c_cairo_fill_preserve(cr : @LinuxRuntime.BoxedHandle) -> Unit = "mbt_cairo_draw_fill_preserve"

///|
#borrow(cr)
extern "C" fn c_cairo_stroke(cr : @LinuxRuntime.BoxedHandle) -> Unit = "mbt_cairo_draw_stroke"

///|
#borrow(cr)
extern "C" fn c_cairo_stroke_preserve(cr : @LinuxRuntime.BoxedHandle) -> Unit = "mbt_cairo_draw_stroke_preserve"

///|
#borrow(cr)
extern "C" fn c_cairo_paint(cr : @LinuxRuntime.BoxedHandle) -> Unit = "mbt_cairo_draw_paint"

///|
pub fn Context::save(self : Context) -> Unit {
  let h = self.as_boxed()
  c_cairo_save(h)
  @LinuxRuntime.keep_alive_boxed(h)
}

///|
pub fn Context::restore(self : Context) -> Unit {
  let h = self.as_boxed()
  c_cairo_restore(h)
  @LinuxRuntime.keep_alive_boxed(h)
}

///|
pub fn Context::set_source_rgb(
  self : Context,
  r : Double,
  g : Double,
  b : Double,
) -> Unit {
  let h = self.as_boxed()
  c_cairo_set_source_rgb(h, r, g, b)
  @LinuxRuntime.keep_alive_boxed(h)
}

///|
pub fn Context::set_source_rgba(
  self : Context,
  r : Double,
  g : Double,
  b : Double,
  a : Double,
) -> Unit {
  let h = self.as_boxed()
  c_cairo_set_source_rgba(h, r, g, b, a)
  @LinuxRuntime.keep_alive_boxed(h)
}

///|
pub fn Context::set_line_width(self : Context, width : Double) -> Unit {
  let h = self.as_boxed()
  c_cairo_set_line_width(h, width)
  @LinuxRuntime.keep_alive_boxed(h)
}

///|
pub fn Context::move_to(self : Context, x : Double, y : Double) -> Unit {
  let h = self.as_boxed()
  c_cairo_move_to(h, x, y)
  @LinuxRuntime.keep_alive_boxed(h)
}

///|
pub fn Context::line_to(self : Context, x : Double, y : Double) -> Unit {
  let h = self.as_boxed()
  c_cairo_line_to(h, x, y)
  @LinuxRuntime.keep_alive_boxed(h)
}

///|
pub fn Context::rectangle(
  self : Context,
  x : Double,
  y : Double,
  width : Double,
  height : Double,
) -> Unit {
  let h = self.as_boxed()
  c_cairo_rectangle(h, x, y, width, height)
  @LinuxRuntime.keep_alive_boxed(h)
}

///|
pub fn Context::arc(
  self : Context,
  xc : Double,
  yc : Double,
  radius : Double,
  angle1 : Double,
  angle2 : Double,
) -> Unit {
  let h = self.as_boxed()
  c_cairo_arc(h, xc, yc, radius, angle1, angle2)
  @LinuxRuntime.keep_alive_boxed(h)
}

///|
pub fn Context::new_path(self : Context) -> Unit {
  let h = self.as_boxed()
  c_cairo_new_path(h)
  @LinuxRuntime.keep_alive_boxed(h)
}

///|
pub fn Context::new_sub_path(self : Context) -> Unit {
  let h = self.as_boxed()
  c_cairo_new_sub_path(h)
  @LinuxRuntime.keep_alive_boxed(h)
}

///|
pub fn Context::close_path(self : Context) -> Unit {
  let h = self.as_boxed()
  c_cairo_close_path(h)
  @LinuxRuntime.keep_alive_boxed(h)
}

///|
pub fn Context::fill(self : Context) -> Unit {
  let h = self.as_boxed()
  c_cairo_fill(h)
  @LinuxRuntime.keep_alive_boxed(h)
}

///|
pub fn Context::fill_preserve(self : Context) -> Unit {
  let h = self.as_boxed()
  c_cairo_fill_preserve(h)
  @LinuxRuntime.keep_alive_boxed(h)
}

///|
pub fn Context::stroke(self : Context) -> Unit {
  let h = self.as_boxed()
  c_cairo_stroke(h)
  @LinuxRuntime.keep_alive_boxed(h)
}

///|
pub fn Context::stroke_preserve(self : Context) -> Unit {
  let h = self.as_boxed()
  c_cairo_stroke_preserve(h)
  @LinuxRuntime.keep_alive_boxed(h)
}

///|
pub fn Context::paint(self : Context) -> Unit {
  let h = self.as_boxed()
  c_cairo_paint(h)
  @LinuxRuntime.keep_alive_boxed(h)
}

///|
/// Trace a rounded rectangle subpath (`x`, `y`, `width`, `height`, corner `radius`).
pub fn Context::rounded_rect(
  self : Context,
  x : Double,
  y : Double,
  width : Double,
  height : Double,
  radius : Double,
) -> Unit {
  let max_r = if width < height { width / 2.0 } else { height / 2.0 }
  let r = if radius < 0.0 {
    0.0
  } else if radius > max_r {
    max_r
  } else {
    radius
  }
  if r == 0.0 {
    self.rectangle(x, y, width, height)
    return
  }
  let pi = 3.141592653589793
  let half_pi = pi / 2.0
  self.new_sub_path()
  self.arc(x + width - r, y + r, r, -half_pi, 0.0)
  self.arc(x + width - r, y + height - r, r, 0.0, half_pi)
  self.arc(x + r, y + height - r, r, half_pi, pi)
  self.arc(x + r, y + r, r, pi, pi + half_pi)
  self.close_path()
}

///|
/// 2D affine transformation matrix (`cairo_matrix_t`).
#derive(Eq, Debug)
pub(all) struct Matrix {
  mut xx : Double
  mut yx : Double
  mut xy : Double
  mut yy : Double
  mut x0 : Double
  mut y0 : Double
}

///|
pub extend Matrix with Eq::{equal, not_equal}

///|
pub extend Matrix with @debug.Debug::{to_repr}

///|
pub impl Show for Matrix with fn output(self, logger) {
  logger.write_string(
    "Matrix(\{self.xx}, \{self.yx}, \{self.xy}, \{self.yy}, \{self.x0}, \{self.y0})",
  )
}

///|
pub extend Matrix with Show::{output, to_string}

///|
#borrow(out6)
extern "C" fn c_cairo_matrix_init_rotate(
  radians : Double,
  out6 : FixedArray[Double],
) -> Unit = "mbt_cairo_matrix_init_rotate"

///|
pub fn Matrix::identity() -> Matrix {
  { xx: 1.0, yx: 0.0, xy: 0.0, yy: 1.0, x0: 0.0, y0: 0.0, }
}

///|
pub fn Matrix::new(
  xx : Double,
  yx : Double,
  xy : Double,
  yy : Double,
  x0 : Double,
  y0 : Double,
) -> Matrix {
  { xx, yx, xy, yy, x0, y0, }
}

///|
pub fn Matrix::translate(tx : Double, ty : Double) -> Matrix {
  { xx: 1.0, yx: 0.0, xy: 0.0, yy: 1.0, x0: tx, y0: ty, }
}

///|
pub fn Matrix::scale(sx : Double, sy : Double) -> Matrix {
  { xx: sx, yx: 0.0, xy: 0.0, yy: sy, x0: 0.0, y0: 0.0, }
}

///|
pub fn Matrix::rotate(radians : Double) -> Matrix {
  let out = FixedArray::make(6, 0.0)
  c_cairo_matrix_init_rotate(radians, out)
  { xx: out[0], yx: out[1], xy: out[2], yy: out[3], x0: out[4], y0: out[5], }
}

///|
pub fn Matrix::multiply(a : Matrix, b : Matrix) -> Matrix {
  {
    xx: a.xx * b.xx + a.yx * b.xy,
    yx: a.xx * b.yx + a.yx * b.yy,
    xy: a.xy * b.xx + a.yy * b.xy,
    yy: a.xy * b.yx + a.yy * b.yy,
    x0: a.x0 * b.xx + a.y0 * b.xy + b.x0,
    y0: a.x0 * b.yx + a.y0 * b.yy + b.y0,
  }
}

///|
extern "C" fn c_cairo_image_surface_create(
  fmt : Int32,
  w : Int32,
  h : Int32,
) -> @LinuxRuntime.BoxedHandle = "mbt_cairo_image_surface_create"

///|
#borrow(data)
extern "C" fn c_cairo_image_surface_create_for_data(
  data : Bytes,
  fmt : Int32,
  w : Int32,
  h : Int32,
  has_stride : Int32,
  stride : Int32,
) -> @LinuxRuntime.BoxedHandle = "mbt_cairo_image_surface_create_for_data"

///|
#borrow(s)
extern "C" fn c_cairo_surface_flush(s : @LinuxRuntime.BoxedHandle) -> Unit = "mbt_cairo_surface_flush"

///|
#borrow(s)
extern "C" fn c_cairo_surface_mark_dirty(s : @LinuxRuntime.BoxedHandle) -> Unit = "mbt_cairo_surface_mark_dirty"

///|
#borrow(s)
extern "C" fn c_cairo_image_surface_width(
  s : @LinuxRuntime.BoxedHandle,
) -> Int32 = "mbt_cairo_image_surface_get_width"

///|
#borrow(s)
extern "C" fn c_cairo_image_surface_height(
  s : @LinuxRuntime.BoxedHandle,
) -> Int32 = "mbt_cairo_image_surface_get_height"

///|
#borrow(s)
extern "C" fn c_cairo_image_surface_stride(
  s : @LinuxRuntime.BoxedHandle,
) -> Int32 = "mbt_cairo_image_surface_get_stride"

///|
#borrow(s)
extern "C" fn c_cairo_image_surface_data_bytes(
  s : @LinuxRuntime.BoxedHandle,
) -> Bytes = "mbt_cairo_image_surface_data_bytes"

///|
#borrow(s, dst)
extern "C" fn c_cairo_image_surface_copy_pixels_to(
  s : @LinuxRuntime.BoxedHandle,
  dst : FixedArray[Byte],
  dst_len : Int32,
) -> Int32 = "mbt_cairo_image_surface_copy_pixels_to"

///|
#borrow(s, pixels)
extern "C" fn c_cairo_image_surface_write_pixels(
  s : @LinuxRuntime.BoxedHandle,
  pixels : Bytes,
) -> Int32 = "mbt_cairo_image_surface_write_pixels"

///|
#borrow(s, path)
extern "C" fn c_cairo_surface_write_to_png(
  s : @LinuxRuntime.BoxedHandle,
  path : String,
) -> Int32 = "mbt_cairo_surface_write_to_png"

///|
#borrow(s)
extern "C" fn c_cairo_create_from_surface(
  s : @LinuxRuntime.BoxedHandle,
) -> @LinuxRuntime.BoxedHandle = "mbt_cairo_create_from_surface"

///|
#borrow(cr)
extern "C" fn c_cairo_curve_to(
  cr : @LinuxRuntime.BoxedHandle,
  x1 : Double,
  y1 : Double,
  x2 : Double,
  y2 : Double,
  x3 : Double,
  y3 : Double,
) -> Unit = "mbt_cairo_draw_curve_to"

///|
#borrow(cr)
extern "C" fn c_cairo_rel_curve_to(
  cr : @LinuxRuntime.BoxedHandle,
  dx1 : Double,
  dy1 : Double,
  dx2 : Double,
  dy2 : Double,
  dx3 : Double,
  dy3 : Double,
) -> Unit = "mbt_cairo_draw_rel_curve_to"

///|
#borrow(cr)
extern "C" fn c_cairo_arc_negative(
  cr : @LinuxRuntime.BoxedHandle,
  xc : Double,
  yc : Double,
  radius : Double,
  angle1 : Double,
  angle2 : Double,
) -> Unit = "mbt_cairo_draw_arc_negative"

///|
#borrow(cr)
extern "C" fn c_cairo_clip(cr : @LinuxRuntime.BoxedHandle) -> Unit = "mbt_cairo_draw_clip"

///|
#borrow(cr)
extern "C" fn c_cairo_clip_preserve(cr : @LinuxRuntime.BoxedHandle) -> Unit = "mbt_cairo_draw_clip_preserve"

///|
#borrow(cr)
extern "C" fn c_cairo_reset_clip(cr : @LinuxRuntime.BoxedHandle) -> Unit = "mbt_cairo_draw_reset_clip"

///|
#borrow(cr)
extern "C" fn c_cairo_translate(
  cr : @LinuxRuntime.BoxedHandle,
  tx : Double,
  ty : Double,
) -> Unit = "mbt_cairo_draw_translate"

///|
#borrow(cr)
extern "C" fn c_cairo_scale(
  cr : @LinuxRuntime.BoxedHandle,
  sx : Double,
  sy : Double,
) -> Unit = "mbt_cairo_draw_scale"

///|
#borrow(cr)
extern "C" fn c_cairo_rotate(
  cr : @LinuxRuntime.BoxedHandle,
  angle : Double,
) -> Unit = "mbt_cairo_draw_rotate"

///|
#borrow(cr)
extern "C" fn c_cairo_identity_matrix(cr : @LinuxRuntime.BoxedHandle) -> Unit = "mbt_cairo_draw_identity_matrix"

///|
#borrow(cr)
extern "C" fn c_cairo_transform(
  cr : @LinuxRuntime.BoxedHandle,
  xx : Double,
  yx : Double,
  xy : Double,
  yy : Double,
  x0 : Double,
  y0 : Double,
) -> Unit = "mbt_cairo_draw_transform"

///|
#borrow(cr)
extern "C" fn c_cairo_set_matrix(
  cr : @LinuxRuntime.BoxedHandle,
  xx : Double,
  yx : Double,
  xy : Double,
  yy : Double,
  x0 : Double,
  y0 : Double,
) -> Unit = "mbt_cairo_draw_set_matrix"

///|
#borrow(cr, out6)
extern "C" fn c_cairo_get_matrix(
  cr : @LinuxRuntime.BoxedHandle,
  out6 : FixedArray[Double],
) -> Unit = "mbt_cairo_draw_get_matrix"

///|
extern "C" fn c_cairo_pattern_create_linear(
  x0 : Double,
  y0 : Double,
  x1 : Double,
  y1 : Double,
) -> @LinuxRuntime.BoxedHandle = "mbt_cairo_pattern_create_linear"

///|
extern "C" fn c_cairo_pattern_create_radial(
  cx0 : Double,
  cy0 : Double,
  r0 : Double,
  cx1 : Double,
  cy1 : Double,
  r1 : Double,
) -> @LinuxRuntime.BoxedHandle = "mbt_cairo_pattern_create_radial"

///|
#borrow(p)
extern "C" fn c_cairo_pattern_add_color_stop_rgb(
  p : @LinuxRuntime.BoxedHandle,
  offset : Double,
  r : Double,
  g : Double,
  b : Double,
) -> Unit = "mbt_cairo_pattern_add_color_stop_rgb"

///|
#borrow(p)
extern "C" fn c_cairo_pattern_add_color_stop_rgba(
  p : @LinuxRuntime.BoxedHandle,
  offset : Double,
  r : Double,
  g : Double,
  b : Double,
  a : Double,
) -> Unit = "mbt_cairo_pattern_add_color_stop_rgba"

///|
#borrow(cr, pat)
extern "C" fn c_cairo_set_source(
  cr : @LinuxRuntime.BoxedHandle,
  pat : @LinuxRuntime.BoxedHandle,
) -> Unit = "mbt_cairo_draw_set_source"

///|
#borrow(cr, s)
extern "C" fn c_cairo_set_source_surface(
  cr : @LinuxRuntime.BoxedHandle,
  s : @LinuxRuntime.BoxedHandle,
  x : Double,
  y : Double,
) -> Unit = "mbt_cairo_draw_set_source_surface"

///|
#borrow(cr)
extern "C" fn c_cairo_set_operator(
  cr : @LinuxRuntime.BoxedHandle,
  op : Int32,
) -> Unit = "mbt_cairo_draw_set_operator"

///|
#borrow(cr, dashes)
extern "C" fn c_cairo_set_dash(
  cr : @LinuxRuntime.BoxedHandle,
  dashes : FixedArray[Double],
  n : Int32,
  offset : Double,
) -> Unit = "mbt_cairo_draw_set_dash"

///|
#borrow(cr)
extern "C" fn c_cairo_set_line_cap(
  cr : @LinuxRuntime.BoxedHandle,
  cap : Int32,
) -> Unit = "mbt_cairo_draw_set_line_cap"

///|
#borrow(cr)
extern "C" fn c_cairo_set_line_join(
  cr : @LinuxRuntime.BoxedHandle,
  join : Int32,
) -> Unit = "mbt_cairo_draw_set_line_join"

///|
#borrow(cr)
extern "C" fn c_cairo_set_fill_rule(
  cr : @LinuxRuntime.BoxedHandle,
  rule : Int32,
) -> Unit = "mbt_cairo_draw_set_fill_rule"

///|
#borrow(cr)
extern "C" fn c_cairo_paint_with_alpha(
  cr : @LinuxRuntime.BoxedHandle,
  alpha : Double,
) -> Unit = "mbt_cairo_draw_paint_with_alpha"

///|
#borrow(cr, s)
extern "C" fn c_cairo_mask_surface(
  cr : @LinuxRuntime.BoxedHandle,
  s : @LinuxRuntime.BoxedHandle,
  sx : Double,
  sy : Double,
) -> Unit = "mbt_cairo_draw_mask_surface"

///|
#borrow(cr)
extern "C" fn c_cairo_push_group(cr : @LinuxRuntime.BoxedHandle) -> Unit = "mbt_cairo_draw_push_group"

///|
#borrow(cr)
extern "C" fn c_cairo_pop_group(
  cr : @LinuxRuntime.BoxedHandle,
) -> @LinuxRuntime.BoxedHandle = "mbt_cairo_draw_pop_group"

///|
#borrow(cr)
extern "C" fn c_cairo_pop_group_to_source(
  cr : @LinuxRuntime.BoxedHandle,
) -> Unit = "mbt_cairo_draw_pop_group_to_source"

///|
/// Create an in-memory image `Surface` with the given pixel `format`, `width`, and `height`.
pub fn Surface::create_image(
  format : Format,
  width : Int32,
  height : Int32,
) -> Surface {
  Surface::from_boxed(
    c_cairo_image_surface_create(format.to_raw(), width, height),
  )
}

///|
/// Create an in-memory image `Surface` (alias of `Surface::create_image`).
pub fn create_image_surface(
  format : Format,
  width : Int32,
  height : Int32,
) -> Surface {
  Surface::create_image(format, width, height)
}

///|
/// Create an image `Surface` initialized with a copy of `data` (`Bytes`),
/// owning the copied buffer for the lifetime of the underlying `cairo_surface_t`.
/// `format` is a raw Cairo format (`Format::to_raw()`), and `stride` defaults to
/// `cairo_format_stride_for_width(format, width)` when omitted.
pub fn Surface::create_for_data(
  data : Bytes,
  format : Int32,
  width : Int32,
  height : Int32,
  stride? : Int32,
) -> Surface {
  let (has_stride, stride_val) = match stride {
    Some(s) => (1, s)
    None => (0, 0)
  }
  let h = c_cairo_image_surface_create_for_data(
    data, format, width, height, has_stride, stride_val,
  )
  @LinuxRuntime.keep_alive_bytes(data)
  Surface::from_boxed(h)
}

///|
/// Flush pending drawing operations onto `self`.
pub fn Surface::flush(self : Surface) -> Unit {
  let h = self.as_boxed()
  c_cairo_surface_flush(h)
  @LinuxRuntime.keep_alive_boxed(h)
}

///|
/// Notify Cairo that `self`'s backing pixel buffer was modified externally.
pub fn Surface::mark_dirty(self : Surface) -> Unit {
  let h = self.as_boxed()
  c_cairo_surface_mark_dirty(h)
  @LinuxRuntime.keep_alive_boxed(h)
}

///|
/// Image surface width in pixels.
pub fn Surface::width(self : Surface) -> Int32 {
  let h = self.as_boxed()
  let v = c_cairo_image_surface_width(h)
  @LinuxRuntime.keep_alive_boxed(h)
  v
}

///|
/// Image surface height in pixels.
pub fn Surface::height(self : Surface) -> Int32 {
  let h = self.as_boxed()
  let v = c_cairo_image_surface_height(h)
  @LinuxRuntime.keep_alive_boxed(h)
  v
}

///|
/// Image surface stride in bytes per row.
pub fn Surface::stride(self : Surface) -> Int32 {
  let h = self.as_boxed()
  let v = c_cairo_image_surface_stride(h)
  @LinuxRuntime.keep_alive_boxed(h)
  v
}

///|
/// Flush `self` and return a copy of its pixel buffer as `Bytes`.
pub fn Surface::data_bytes(self : Surface) -> Bytes {
  let h = self.as_boxed()
  let b = c_cairo_image_surface_data_bytes(h)
  @LinuxRuntime.keep_alive_boxed(h)
  b
}

///|
/// Flush `self` and copy up to `dst.length()` bytes into `dst`; returns bytes copied.
pub fn Surface::copy_pixels_to(self : Surface, dst : FixedArray[Byte]) -> Int32 {
  let h = self.as_boxed()
  let n = c_cairo_image_surface_copy_pixels_to(h, dst, dst.length())
  @LinuxRuntime.keep_alive_boxed(h)
  n
}

///|
/// Flush `self`, copy up to `min(pixels.length(), stride * height)` bytes into
/// `self`'s pixel buffer, and mark the surface dirty; returns bytes written.
pub fn Surface::write_pixels(self : Surface, pixels : Bytes) -> Int32 {
  let h = self.as_boxed()
  let n = c_cairo_image_surface_write_pixels(h, pixels)
  @LinuxRuntime.keep_alive_boxed(h)
  @LinuxRuntime.keep_alive_bytes(pixels)
  n
}

///|
/// Write `self` to a PNG file at `path`.
pub fn Surface::write_png(self : Surface, path : String) -> Status {
  let h = self.as_boxed()
  let st = c_cairo_surface_write_to_png(h, path)
  @LinuxRuntime.keep_alive_boxed(h)
  Status::from_raw(st)
}

///|
/// Create a `Cairo.Context` targeting `surface`.
pub fn Context::from_surface(surface : Surface) -> Context {
  let sh = surface.as_boxed()
  let ctx = Context::from_boxed(c_cairo_create_from_surface(sh))
  @LinuxRuntime.keep_alive_boxed(sh)
  ctx
}

///|
pub fn Context::curve_to(
  self : Context,
  x1 : Double,
  y1 : Double,
  x2 : Double,
  y2 : Double,
  x3 : Double,
  y3 : Double,
) -> Unit {
  let h = self.as_boxed()
  c_cairo_curve_to(h, x1, y1, x2, y2, x3, y3)
  @LinuxRuntime.keep_alive_boxed(h)
}

///|
pub fn Context::rel_curve_to(
  self : Context,
  dx1 : Double,
  dy1 : Double,
  dx2 : Double,
  dy2 : Double,
  dx3 : Double,
  dy3 : Double,
) -> Unit {
  let h = self.as_boxed()
  c_cairo_rel_curve_to(h, dx1, dy1, dx2, dy2, dx3, dy3)
  @LinuxRuntime.keep_alive_boxed(h)
}

///|
pub fn Context::arc_negative(
  self : Context,
  xc : Double,
  yc : Double,
  radius : Double,
  angle1 : Double,
  angle2 : Double,
) -> Unit {
  let h = self.as_boxed()
  c_cairo_arc_negative(h, xc, yc, radius, angle1, angle2)
  @LinuxRuntime.keep_alive_boxed(h)
}

///|
pub fn Context::clip(self : Context) -> Unit {
  let h = self.as_boxed()
  c_cairo_clip(h)
  @LinuxRuntime.keep_alive_boxed(h)
}

///|
pub fn Context::clip_preserve(self : Context) -> Unit {
  let h = self.as_boxed()
  c_cairo_clip_preserve(h)
  @LinuxRuntime.keep_alive_boxed(h)
}

///|
pub fn Context::reset_clip(self : Context) -> Unit {
  let h = self.as_boxed()
  c_cairo_reset_clip(h)
  @LinuxRuntime.keep_alive_boxed(h)
}

///|
pub fn Context::translate(self : Context, tx : Double, ty : Double) -> Unit {
  let h = self.as_boxed()
  c_cairo_translate(h, tx, ty)
  @LinuxRuntime.keep_alive_boxed(h)
}

///|
pub fn Context::scale(self : Context, sx : Double, sy : Double) -> Unit {
  let h = self.as_boxed()
  c_cairo_scale(h, sx, sy)
  @LinuxRuntime.keep_alive_boxed(h)
}

///|
pub fn Context::rotate(self : Context, angle : Double) -> Unit {
  let h = self.as_boxed()
  c_cairo_rotate(h, angle)
  @LinuxRuntime.keep_alive_boxed(h)
}

///|
pub fn Context::identity_matrix(self : Context) -> Unit {
  let h = self.as_boxed()
  c_cairo_identity_matrix(h)
  @LinuxRuntime.keep_alive_boxed(h)
}

///|
pub fn Context::transform(self : Context, matrix : Matrix) -> Unit {
  let h = self.as_boxed()
  c_cairo_transform(
    h,
    matrix.xx,
    matrix.yx,
    matrix.xy,
    matrix.yy,
    matrix.x0,
    matrix.y0,
  )
  @LinuxRuntime.keep_alive_boxed(h)
}

///|
pub fn Context::set_matrix(self : Context, matrix : Matrix) -> Unit {
  let h = self.as_boxed()
  c_cairo_set_matrix(
    h,
    matrix.xx,
    matrix.yx,
    matrix.xy,
    matrix.yy,
    matrix.x0,
    matrix.y0,
  )
  @LinuxRuntime.keep_alive_boxed(h)
}

///|
pub fn Context::get_matrix(self : Context) -> Matrix {
  let h = self.as_boxed()
  let out = FixedArray::make(6, 0.0)
  c_cairo_get_matrix(h, out)
  @LinuxRuntime.keep_alive_boxed(h)
  { xx: out[0], yx: out[1], xy: out[2], yy: out[3], x0: out[4], y0: out[5], }
}

///|
pub fn Pattern::linear_gradient(
  x0 : Double,
  y0 : Double,
  x1 : Double,
  y1 : Double,
) -> Pattern {
  Pattern::from_boxed(c_cairo_pattern_create_linear(x0, y0, x1, y1))
}

///|
pub fn Pattern::radial_gradient(
  cx0 : Double,
  cy0 : Double,
  radius0 : Double,
  cx1 : Double,
  cy1 : Double,
  radius1 : Double,
) -> Pattern {
  Pattern::from_boxed(
    c_cairo_pattern_create_radial(cx0, cy0, radius0, cx1, cy1, radius1),
  )
}

///|
pub fn Pattern::add_color_stop_rgb(
  self : Pattern,
  offset : Double,
  r : Double,
  g : Double,
  b : Double,
) -> Unit {
  let h = self.as_boxed()
  c_cairo_pattern_add_color_stop_rgb(h, offset, r, g, b)
  @LinuxRuntime.keep_alive_boxed(h)
}

///|
pub fn Pattern::add_color_stop_rgba(
  self : Pattern,
  offset : Double,
  r : Double,
  g : Double,
  b : Double,
  a : Double,
) -> Unit {
  let h = self.as_boxed()
  c_cairo_pattern_add_color_stop_rgba(h, offset, r, g, b, a)
  @LinuxRuntime.keep_alive_boxed(h)
}

///|
pub fn Context::set_source_pattern(self : Context, pattern : Pattern) -> Unit {
  let h = self.as_boxed()
  let ph = pattern.as_boxed()
  c_cairo_set_source(h, ph)
  @LinuxRuntime.keep_alive_boxed(h)
  @LinuxRuntime.keep_alive_boxed(ph)
}

///|
pub fn Context::set_source_surface(
  self : Context,
  surface : Surface,
  x~ : Double = 0.0,
  y~ : Double = 0.0,
) -> Unit {
  let h = self.as_boxed()
  let sh = surface.as_boxed()
  c_cairo_set_source_surface(h, sh, x, y)
  @LinuxRuntime.keep_alive_boxed(h)
  @LinuxRuntime.keep_alive_boxed(sh)
}

///|
pub fn Context::set_operator(self : Context, op : Operator) -> Unit {
  let h = self.as_boxed()
  c_cairo_set_operator(h, op.to_raw())
  @LinuxRuntime.keep_alive_boxed(h)
}

///|
pub fn Context::set_dash(
  self : Context,
  dashes : ArrayView[Double],
  offset~ : Double = 0.0,
) -> Unit {
  let h = self.as_boxed()
  let arr = FixedArray::makei(dashes.length(), fn(i) { dashes[i] })
  c_cairo_set_dash(h, arr, dashes.length(), offset)
  @LinuxRuntime.keep_alive_boxed(h)
}

///|
pub fn Context::set_line_cap(self : Context, cap : LineCap) -> Unit {
  let h = self.as_boxed()
  c_cairo_set_line_cap(h, cap.to_raw())
  @LinuxRuntime.keep_alive_boxed(h)
}

///|
pub fn Context::set_line_join(self : Context, join : LineJoin) -> Unit {
  let h = self.as_boxed()
  c_cairo_set_line_join(h, join.to_raw())
  @LinuxRuntime.keep_alive_boxed(h)
}

///|
pub fn Context::set_fill_rule(self : Context, rule : FillRule) -> Unit {
  let h = self.as_boxed()
  c_cairo_set_fill_rule(h, rule.to_raw())
  @LinuxRuntime.keep_alive_boxed(h)
}

///|
pub fn Context::paint_with_alpha(self : Context, alpha : Double) -> Unit {
  let h = self.as_boxed()
  c_cairo_paint_with_alpha(h, alpha)
  @LinuxRuntime.keep_alive_boxed(h)
}

///|
pub fn Context::mask_surface(
  self : Context,
  surface : Surface,
  x~ : Double = 0.0,
  y~ : Double = 0.0,
) -> Unit {
  let h = self.as_boxed()
  let sh = surface.as_boxed()
  c_cairo_mask_surface(h, sh, x, y)
  @LinuxRuntime.keep_alive_boxed(h)
  @LinuxRuntime.keep_alive_boxed(sh)
}

///|
pub fn Context::push_group(self : Context) -> Unit {
  let h = self.as_boxed()
  c_cairo_push_group(h)
  @LinuxRuntime.keep_alive_boxed(h)
}

///|
pub fn Context::pop_group(self : Context) -> Pattern {
  let h = self.as_boxed()
  let pat = Pattern::from_boxed(c_cairo_pop_group(h))
  @LinuxRuntime.keep_alive_boxed(h)
  pat
}

///|
pub fn Context::pop_group_to_source(self : Context) -> Unit {
  let h = self.as_boxed()
  c_cairo_pop_group_to_source(h)
  @LinuxRuntime.keep_alive_boxed(h)
}

///|
/// Execute `f` inside a balanced `Context::save()` / `restore()` scope.
pub fn[R] Context::with_save(
  self : Context,
  f : (Context) -> R raise?,
) -> R raise? {
  self.save()
  defer self.restore()
  f(self)
}

///|
/// Execute `f` drawing into a temporary Cairo group and return the resulting `Pattern`.
/// Pops the group cleanly via `defer` even if `f` raises.
pub fn Context::with_group(
  self : Context,
  f : (Context) -> Unit raise?,
) -> Pattern raise? {
  self.push_group()
  let mut popped = false
  defer (if !popped { ignore(self.pop_group()) })
  f(self)
  popped = true
  self.pop_group()
}

///|
extern "C" fn c_cairo_region_create() -> @LinuxRuntime.BoxedHandle = "mbt_cairo_region_create"

///|
#borrow(rect)
extern "C" fn c_cairo_region_create_rectangle(
  rect : @LinuxRuntime.BoxedHandle,
) -> @LinuxRuntime.BoxedHandle = "mbt_cairo_region_create_rectangle"

///|
#borrow(region, rect)
extern "C" fn c_cairo_region_union_rectangle(
  region : @LinuxRuntime.BoxedHandle,
  rect : @LinuxRuntime.BoxedHandle,
) -> Unit = "mbt_cairo_region_union_rectangle"

///|
#borrow(region)
extern "C" fn c_cairo_region_status(
  region : @LinuxRuntime.BoxedHandle,
) -> Int32 = "mbt_cairo_region_status"

///|
#borrow(region)
extern "C" fn c_cairo_region_is_empty(
  region : @LinuxRuntime.BoxedHandle,
) -> Int32 = "mbt_cairo_region_is_empty"

///|
#borrow(region)
extern "C" fn c_cairo_region_num_rectangles(
  region : @LinuxRuntime.BoxedHandle,
) -> Int32 = "mbt_cairo_region_num_rectangles"

///|
#borrow(region)
extern "C" fn c_cairo_region_contains_point(
  region : @LinuxRuntime.BoxedHandle,
  x : Int32,
  y : Int32,
) -> Int32 = "mbt_cairo_region_contains_point"

///|
/// Allocate a new empty `Region` (`cairo_region_create`).
/// Owned by the returned `BoxedHandle` via `cairo_gobject_region_get_type()`.
pub fn Region::create() -> Region {
  Region::from_boxed(c_cairo_region_create())
}

///|
/// Allocate a new `Region` initialized to `rect` (`cairo_region_create_rectangle`).
/// Follows Cairo's native rectangle semantics; owned by the returned `BoxedHandle`.
pub fn Region::create_rectangle(rect : RectangleInt) -> Region {
  let rh = rect.as_boxed()
  let region = Region::from_boxed(c_cairo_region_create_rectangle(rh))
  @LinuxRuntime.keep_alive_boxed(rh)
  region
}

///|
/// Compute the union of `self` with `rect` in place (`cairo_region_union_rectangle`).
/// Follows Cairo's native rectangle semantics (zero-area rectangles are a no-op).
pub fn Region::union_rectangle(self : Region, rect : RectangleInt) -> Unit {
  let h = self.as_boxed()
  let rh = rect.as_boxed()
  c_cairo_region_union_rectangle(h, rh)
  @LinuxRuntime.keep_alive_boxed(h)
  @LinuxRuntime.keep_alive_boxed(rh)
}

///|
/// Query the current error status of `self` (`cairo_region_status`).
pub fn Region::status(self : Region) -> Status {
  let h = self.as_boxed()
  let st = c_cairo_region_status(h)
  @LinuxRuntime.keep_alive_boxed(h)
  Status::from_raw(st)
}

///|
/// Return `true` when `self` contains zero area (`cairo_region_is_empty`).
pub fn Region::is_empty(self : Region) -> Bool {
  let h = self.as_boxed()
  let v = c_cairo_region_is_empty(h)
  @LinuxRuntime.keep_alive_boxed(h)
  v != 0
}

///|
/// Return the number of non-overlapping rectangles in `self` (`cairo_region_num_rectangles`).
pub fn Region::num_rectangles(self : Region) -> Int32 {
  let h = self.as_boxed()
  let n = c_cairo_region_num_rectangles(h)
  @LinuxRuntime.keep_alive_boxed(h)
  n
}

///|
/// Return `true` when `(x, y)` lies inside `self` (`cairo_region_contains_point`).
pub fn Region::contains_point(self : Region, x : Int32, y : Int32) -> Bool {
  let h = self.as_boxed()
  let v = c_cairo_region_contains_point(h, x, y)
  @LinuxRuntime.keep_alive_boxed(h)
  v != 0
}
