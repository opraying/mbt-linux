///|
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
