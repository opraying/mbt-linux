///|
/// - **Overlay**: raii-async
///
/// Scoped and batched retained GPU rendering ergonomics for `Gtk::Snapshot`
/// (never overwritten by `LinuxTools`).

///|
/// Translate `self` by `(x, y)` without manually allocating a `@Graphene.Point`.
pub fn Snapshot::translate_xy(self : Snapshot, x : Float, y : Float) -> Unit {
  self.translate(@Graphene.Point::new(x~, y~))
}

///|
/// Execute `f` inside a balanced `save()` / `restore()` scope.
pub fn[R] Snapshot::with_save(
  self : Snapshot,
  f : (Snapshot) -> R raise?,
) -> R raise? {
  self.save()
  defer self.restore()
  f(self)
}

///|
/// Execute `f` translated by `(x, y)` inside a balanced `save()` / `restore()` scope.
pub fn[R] Snapshot::with_translation(
  self : Snapshot,
  x : Float,
  y : Float,
  f : (Snapshot) -> R raise?,
) -> R raise? {
  self.save()
  defer self.restore()
  self.translate_xy(x, y)
  f(self)
}

///|
/// Execute `f` clipped to rectangular `bounds`.
pub fn[R] Snapshot::with_clip(
  self : Snapshot,
  bounds : @Graphene.Rect,
  f : (Snapshot) -> R raise?,
) -> R raise? {
  self.push_clip(bounds)
  defer self.pop()
  f(self)
}

///|
/// Execute `f` clipped to rectangular region `(x, y, width, height)`.
pub fn[R] Snapshot::with_clip_rect(
  self : Snapshot,
  x : Float,
  y : Float,
  width : Float,
  height : Float,
  f : (Snapshot) -> R raise?,
) -> R raise? {
  self.push_clip(@Graphene.Rect::new(x~, y~, width~, height~))
  defer self.pop()
  f(self)
}

///|
/// Execute `f` clipped to a rounded rectangle `(x, y, width, height, radius)`.
pub fn[R] Snapshot::with_rounded_clip(
  self : Snapshot,
  x : Float,
  y : Float,
  width : Float,
  height : Float,
  radius : Float,
  f : (Snapshot) -> R raise?,
) -> R raise? {
  self.push_rounded_clip(@Gsk.RoundedRect::from_rect(x, y, width, height, radius~))
  defer self.pop()
  f(self)
}

///|
/// Execute `f` inside a balanced `push_opacity(opacity)` / `pop()` scope.
pub fn[R] Snapshot::with_opacity(
  self : Snapshot,
  opacity : Double,
  f : (Snapshot) -> R raise?,
) -> R raise? {
  self.push_opacity(opacity)
  defer self.pop()
  f(self)
}

///|
/// Execute `f` inside a balanced `push_blur(radius)` / `pop()` scope.
pub fn[R] Snapshot::with_blur(
  self : Snapshot,
  radius : Double,
  f : (Snapshot) -> R raise?,
) -> R raise? {
  self.push_blur(radius)
  defer self.pop()
  f(self)
}

///|
/// Execute `f` inside a balanced `push_shadow(shadows)` / `pop()` scope.
pub fn[R] Snapshot::with_shadow(
  self : Snapshot,
  shadows : ArrayView[@Gsk.Shadow],
  f : (Snapshot) -> R raise?,
) -> R raise? {
  self.push_shadow(shadows)
  defer self.pop()
  f(self)
}

///|
/// Append a solid-color rectangle directly to `self`.
pub fn Snapshot::append_color_rect(
  self : Snapshot,
  x : Float,
  y : Float,
  width : Float,
  height : Float,
  red : Float,
  green : Float,
  blue : Float,
  alpha? : Float = 1.0F,
) -> Unit {
  self.append_color(
    @Gdk.RGBA::new(red~, green~, blue~, alpha~),
    @Graphene.Rect::new(x~, y~, width~, height~),
  )
}

///|
/// Append a solid-color rounded rectangle directly to `self`.
pub fn Snapshot::append_rounded_color_rect(
  self : Snapshot,
  x : Float,
  y : Float,
  width : Float,
  height : Float,
  radius : Float,
  red : Float,
  green : Float,
  blue : Float,
  alpha? : Float = 1.0F,
) -> Unit {
  if radius > 0.0F {
    self.with_rounded_clip(x, y, width, height, radius, fn(s) {
      s.append_color_rect(x, y, width, height, red, green, blue, alpha~)
    })
  } else {
    self.append_color_rect(x, y, width, height, red, green, blue, alpha~)
  }
}

///|
/// Append a uniform rounded border directly to `self`.
pub fn Snapshot::append_rounded_border(
  self : Snapshot,
  x : Float,
  y : Float,
  width : Float,
  height : Float,
  radius : Float,
  border_width : Float,
  red : Float,
  green : Float,
  blue : Float,
  alpha? : Float = 1.0F,
) -> Unit {
  let outline = @Gsk.RoundedRect::from_rect(x, y, width, height, radius~)
  let c = @Gdk.RGBA::new(red~, green~, blue~, alpha~)
  self.append_border(
    outline,
    [border_width, border_width, border_width, border_width],
    [c, c, c, c],
  )
}

///|
/// Append a linear-gradient rectangle (optionally clipped to `radius > 0.0F`).
pub fn Snapshot::append_linear_gradient_rect(
  self : Snapshot,
  x : Float,
  y : Float,
  width : Float,
  height : Float,
  start_x : Float,
  start_y : Float,
  end_x : Float,
  end_y : Float,
  stops : ArrayView[@Gsk.ColorStop],
  radius? : Float = 0.0F,
) -> Unit {
  let bounds = @Graphene.Rect::new(x~, y~, width~, height~)
  let sp = @Graphene.Point::new(x=start_x, y=start_y)
  let ep = @Graphene.Point::new(x=end_x, y=end_y)
  if radius > 0.0F {
    self.with_rounded_clip(x, y, width, height, radius, fn(s) {
      s.append_linear_gradient(bounds, sp, ep, stops)
    })
  } else {
    self.append_linear_gradient(bounds, sp, ep, stops)
  }
}

///|
/// Append an outset drop shadow around a rounded rectangle directly to `self`.
pub fn Snapshot::append_outset_shadow_rect(
  self : Snapshot,
  x : Float,
  y : Float,
  width : Float,
  height : Float,
  radius : Float,
  red : Float,
  green : Float,
  blue : Float,
  alpha : Float,
  dx : Float,
  dy : Float,
  spread? : Float = 0.0F,
  blur_radius? : Float = 0.0F,
) -> Unit {
  let outline = @Gsk.RoundedRect::from_rect(x, y, width, height, radius~)
  let color = @Gdk.RGBA::new(red~, green~, blue~, alpha~)
  self.append_outset_shadow(outline, color, dx, dy, spread, blur_radius)
}

///|
/// Append an inset shadow inside a rounded rectangle directly to `self`.
pub fn Snapshot::append_inset_shadow_rect(
  self : Snapshot,
  x : Float,
  y : Float,
  width : Float,
  height : Float,
  radius : Float,
  red : Float,
  green : Float,
  blue : Float,
  alpha : Float,
  dx : Float,
  dy : Float,
  spread? : Float = 0.0F,
  blur_radius? : Float = 0.0F,
) -> Unit {
  let outline = @Gsk.RoundedRect::from_rect(x, y, width, height, radius~)
  let color = @Gdk.RGBA::new(red~, green~, blue~, alpha~)
  self.append_inset_shadow(outline, color, dx, dy, spread, blur_radius)
}

///|
/// Append a styled rounded card (optional outset shadow + rounded fill +
/// optional rounded border) in one call.
pub fn Snapshot::append_card(
  self : Snapshot,
  x : Float,
  y : Float,
  width : Float,
  height : Float,
  radius : Float,
  fill : @Gdk.RGBA,
  border_width? : Float = 0.0F,
  border_color? : @Gdk.RGBA,
  shadow_color? : @Gdk.RGBA,
  shadow_dx? : Float = 0.0F,
  shadow_dy? : Float = 4.0F,
  shadow_spread? : Float = 0.0F,
  shadow_blur? : Float = 12.0F,
) -> Unit {
  let outline = @Gsk.RoundedRect::from_rect(x, y, width, height, radius~)
  match shadow_color {
    Some(sc) =>
      self.append_outset_shadow(
        outline,
        sc,
        shadow_dx,
        shadow_dy,
        shadow_spread,
        shadow_blur,
      )
    None => ()
  }
  self.append_rounded_color_rect(
    x,
    y,
    width,
    height,
    radius,
    fill.red(),
    fill.green(),
    fill.blue(),
    alpha=fill.alpha(),
  )
  match border_color {
    Some(bc) =>
      if border_width > 0.0F {
        self.append_border(
          outline,
          [border_width, border_width, border_width, border_width],
          [bc, bc, bc, bc],
        )
      }
    None => ()
  }
}

///|
/// Append a batch of retained `@Gsk.RenderNode`s to `self`.
pub fn Snapshot::append_nodes(
  self : Snapshot,
  nodes : ArrayView[@Gsk.RenderNode],
) -> Unit {
  for node in nodes {
    self.append_node(node)
  }
}

///|
/// Record retained GPU render commands using a fresh `Gtk.Snapshot` and return
/// the resulting `@Gsk.RenderNode?` (`to_node()`).
pub fn Snapshot::build_node(f : (Snapshot) -> Unit) -> @Gsk.RenderNode? {
  let snap = Snapshot::new()
  f(snap)
  snap.to_node()
}
