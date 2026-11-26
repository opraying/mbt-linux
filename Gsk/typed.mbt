///|
/// - **Overlay**: builder-values
///
/// Hand-written ergonomic helpers for `Gsk` value structs (`ColorStop`,
/// `Shadow`, `RoundedRect`) and retained `RenderNode` / `ContainerNode`
/// builders (never overwritten by `LinuxTools`).

///|
extern "C" fn c_gsk_color_stop_create(
  offset : Float,
  r : Float,
  g : Float,
  b : Float,
  a : Float,
) -> @LinuxRuntime.BoxedHandle = "mbt_gsk_color_stop_create"

///|
#borrow(stop, out5)
extern "C" fn c_gsk_color_stop_read(
  stop : @LinuxRuntime.BoxedHandle,
  out5 : FixedArray[Float],
) -> Int32 = "mbt_gsk_color_stop_read"

///|
extern "C" fn c_gsk_shadow_create(
  r : Float,
  g : Float,
  b : Float,
  a : Float,
  dx : Float,
  dy : Float,
  radius : Float,
) -> @LinuxRuntime.BoxedHandle = "mbt_gsk_shadow_create"

///|
#borrow(shadow, out7)
extern "C" fn c_gsk_shadow_read(
  shadow : @LinuxRuntime.BoxedHandle,
  out7 : FixedArray[Float],
) -> Int32 = "mbt_gsk_shadow_read"

///|
#borrow(children)
extern "C" fn c_gsk_container_node_new(
  children : FixedArray[@LinuxRuntime.BoxedHandle],
) -> @LinuxRuntime.BoxedHandle = "mbt_gsk_container_node_new"

///|
/// Construct a `Gsk.ColorStop` from `offset` (`0.0..1.0`) and RGBA channels.
pub fn ColorStop::from_rgba(
  offset : Float,
  red : Float,
  green : Float,
  blue : Float,
  alpha~ : Float = 1.0F,
) -> ColorStop {
  ColorStop::from_boxed(
    c_gsk_color_stop_create(offset, red, green, blue, alpha),
  )
}

///|
/// Construct a `Gsk.ColorStop` from `offset` and a `@Gdk.RGBA`.
pub fn ColorStop::with_color(offset : Float, color : @Gdk.RGBA) -> ColorStop {
  ColorStop::from_rgba(
    offset,
    color.red(),
    color.green(),
    color.blue(),
    alpha=color.alpha(),
  )
}

///|
/// Read `offset` (`0.0..1.0`) of `self`.
pub fn ColorStop::offset(self : ColorStop) -> Float {
  let h = self.as_boxed()
  let out5 : FixedArray[Float] = [0.0F, 0.0F, 0.0F, 0.0F, 0.0F]
  let _ = c_gsk_color_stop_read(h, out5)
  @LinuxRuntime.keep_alive_boxed(h)
  out5[0]
}

///|
/// Read the `@Gdk.RGBA` color of `self`.
pub fn ColorStop::rgba(self : ColorStop) -> @Gdk.RGBA {
  let h = self.as_boxed()
  let out5 : FixedArray[Float] = [0.0F, 0.0F, 0.0F, 0.0F, 0.0F]
  let _ = c_gsk_color_stop_read(h, out5)
  @LinuxRuntime.keep_alive_boxed(h)
  @Gdk.RGBA::new(red=out5[1], green=out5[2], blue=out5[3], alpha=out5[4])
}

///|
/// Construct a `Gsk.Shadow` from RGBA color, `(dx, dy)` offset, and blur `radius`.
pub fn Shadow::from_rgba(
  red : Float,
  green : Float,
  blue : Float,
  alpha : Float,
  dx : Float,
  dy : Float,
  radius : Float,
) -> Shadow {
  Shadow::from_boxed(
    c_gsk_shadow_create(red, green, blue, alpha, dx, dy, radius),
  )
}

///|
/// Construct a `Gsk.Shadow` from a `@Gdk.RGBA`, `(dx, dy)` offset, and blur `radius`.
pub fn Shadow::with_color(
  color : @Gdk.RGBA,
  dx : Float,
  dy : Float,
  radius : Float,
) -> Shadow {
  Shadow::from_rgba(
    color.red(),
    color.green(),
    color.blue(),
    color.alpha(),
    dx,
    dy,
    radius,
  )
}

///|
/// Read horizontal shadow offset `dx`.
pub fn Shadow::dx(self : Shadow) -> Float {
  let h = self.as_boxed()
  let out7 : FixedArray[Float] = [0.0F, 0.0F, 0.0F, 0.0F, 0.0F, 0.0F, 0.0F]
  let _ = c_gsk_shadow_read(h, out7)
  @LinuxRuntime.keep_alive_boxed(h)
  out7[4]
}

///|
/// Read vertical shadow offset `dy`.
pub fn Shadow::dy(self : Shadow) -> Float {
  let h = self.as_boxed()
  let out7 : FixedArray[Float] = [0.0F, 0.0F, 0.0F, 0.0F, 0.0F, 0.0F, 0.0F]
  let _ = c_gsk_shadow_read(h, out7)
  @LinuxRuntime.keep_alive_boxed(h)
  out7[5]
}

///|
/// Read blur `radius` of `self`.
pub fn Shadow::radius(self : Shadow) -> Float {
  let h = self.as_boxed()
  let out7 : FixedArray[Float] = [0.0F, 0.0F, 0.0F, 0.0F, 0.0F, 0.0F, 0.0F]
  let _ = c_gsk_shadow_read(h, out7)
  @LinuxRuntime.keep_alive_boxed(h)
  out7[6]
}

///|
/// Read the `@Gdk.RGBA` color of `self`.
pub fn Shadow::rgba(self : Shadow) -> @Gdk.RGBA {
  let h = self.as_boxed()
  let out7 : FixedArray[Float] = [0.0F, 0.0F, 0.0F, 0.0F, 0.0F, 0.0F, 0.0F]
  let _ = c_gsk_shadow_read(h, out7)
  @LinuxRuntime.keep_alive_boxed(h)
  @Gdk.RGBA::new(red=out7[0], green=out7[1], blue=out7[2], alpha=out7[3])
}

///|
/// Construct a uniform-radius `Gsk.RoundedRect` from `(x, y, width, height, radius)`.
pub fn RoundedRect::from_rect(
  x : Float,
  y : Float,
  width : Float,
  height : Float,
  radius~ : Float = 0.0F,
) -> RoundedRect {
  let rr = RoundedRect::new()
  let bounds = @Graphene.Rect::new(x~, y~, width~, height~)
  ignore(rr.init_from_rect(bounds, radius))
  rr
}

///|
/// Construct a `Gsk.RoundedRect` with independent circular corner radii.
pub fn RoundedRect::from_radii(
  x : Float,
  y : Float,
  width : Float,
  height : Float,
  top_left : Float,
  top_right : Float,
  bottom_right : Float,
  bottom_left : Float,
) -> RoundedRect {
  let rr = RoundedRect::new()
  let bounds = @Graphene.Rect::new(x~, y~, width~, height~)
  let tl = @Graphene.Size::new(width=top_left, height=top_left)
  let tr = @Graphene.Size::new(width=top_right, height=top_right)
  let br = @Graphene.Size::new(width=bottom_right, height=bottom_right)
  let bl = @Graphene.Size::new(width=bottom_left, height=bottom_left)
  ignore(rr.init_(bounds, tl, tr, br, bl))
  rr
}

///|
/// Create a `Gsk.ContainerNode` containing `children` (`gsk_container_node_new`).
pub fn ContainerNode::new(children : ArrayView[RenderNode]) -> ContainerNode {
  let handles = FixedArray::makei(children.length(), fn(i) {
    children[i].as_boxed()
  })
  let raw = c_gsk_container_node_new(handles)
  for h in handles {
    @LinuxRuntime.keep_alive_boxed(h)
  }
  ContainerNode::from_boxed(raw)
}

///|
/// Compose multiple `RenderNode`s into a `ContainerNode` (upcast to `RenderNode`).
pub fn RenderNode::container(children : ArrayView[RenderNode]) -> RenderNode {
  ContainerNode::new(children).as_gsk_render_node()
}

///|
/// Build a solid-color rectangular `RenderNode`.
pub fn RenderNode::color_rect(
  x : Float,
  y : Float,
  width : Float,
  height : Float,
  red : Float,
  green : Float,
  blue : Float,
  alpha~ : Float = 1.0F,
) -> RenderNode {
  let color = @Gdk.RGBA::new(red~, green~, blue~, alpha~)
  let rect = @Graphene.Rect::new(x~, y~, width~, height~)
  ColorNode::new(color, rect).as_gsk_render_node()
}

///|
/// Build a solid-color rounded-rectangle `RenderNode` (clipped via
/// `RoundedClipNode` when `radius > 0.0F`).
pub fn RenderNode::rounded_color_rect(
  x : Float,
  y : Float,
  width : Float,
  height : Float,
  radius : Float,
  red : Float,
  green : Float,
  blue : Float,
  alpha~ : Float = 1.0F,
) -> RenderNode {
  let base = RenderNode::color_rect(
    x,
    y,
    width,
    height,
    red,
    green,
    blue,
    alpha~,
  )
  if radius > 0.0F {
    let outline = RoundedRect::from_rect(x, y, width, height, radius~)
    RoundedClipNode::new(base, outline).as_gsk_render_node()
  } else {
    base
  }
}

///|
/// Build a uniform-width, uniform-color rounded border `RenderNode`.
pub fn RenderNode::rounded_border(
  x : Float,
  y : Float,
  width : Float,
  height : Float,
  radius : Float,
  border_width : Float,
  red : Float,
  green : Float,
  blue : Float,
  alpha~ : Float = 1.0F,
) -> RenderNode {
  let outline = RoundedRect::from_rect(x, y, width, height, radius~)
  let c = @Gdk.RGBA::new(red~, green~, blue~, alpha~)
  BorderNode::new(
    outline,
    [border_width, border_width, border_width, border_width],
    [c, c, c, c],
  ).as_gsk_render_node()
}

///|
/// Build a linear-gradient `RenderNode` (optionally clipped to `radius > 0.0F`).
pub fn RenderNode::linear_gradient(
  x : Float,
  y : Float,
  width : Float,
  height : Float,
  start_x : Float,
  start_y : Float,
  end_x : Float,
  end_y : Float,
  stops : ArrayView[ColorStop],
  radius~ : Float = 0.0F,
) -> RenderNode {
  let bounds = @Graphene.Rect::new(x~, y~, width~, height~)
  let start_pt = @Graphene.Point::new(x=start_x, y=start_y)
  let end_pt = @Graphene.Point::new(x=end_x, y=end_y)
  let grad = LinearGradientNode::new(bounds, start_pt, end_pt, stops).as_gsk_render_node()
  if radius > 0.0F {
    let outline = RoundedRect::from_rect(x, y, width, height, radius~)
    RoundedClipNode::new(grad, outline).as_gsk_render_node()
  } else {
    grad
  }
}

///|
/// Build an outset drop-shadow `RenderNode` around a rounded rectangle.
pub fn RenderNode::outset_shadow(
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
  spread~ : Float = 0.0F,
  blur_radius~ : Float = 0.0F,
) -> RenderNode {
  let outline = RoundedRect::from_rect(x, y, width, height, radius~)
  let color = @Gdk.RGBA::new(red~, green~, blue~, alpha~)
  OutsetShadowNode::new(outline, color, dx, dy, spread, blur_radius).as_gsk_render_node()
}

///|
/// Build an inset shadow `RenderNode` inside a rounded rectangle.
pub fn RenderNode::inset_shadow(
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
  spread~ : Float = 0.0F,
  blur_radius~ : Float = 0.0F,
) -> RenderNode {
  let outline = RoundedRect::from_rect(x, y, width, height, radius~)
  let color = @Gdk.RGBA::new(red~, green~, blue~, alpha~)
  InsetShadowNode::new(outline, color, dx, dy, spread, blur_radius).as_gsk_render_node()
}

///|
/// Clip `self` to a rectangular region (`ClipNode`).
pub fn RenderNode::clip_rect(
  self : RenderNode,
  x : Float,
  y : Float,
  width : Float,
  height : Float,
) -> RenderNode {
  let clip = @Graphene.Rect::new(x~, y~, width~, height~)
  ClipNode::new(self, clip).as_gsk_render_node()
}

///|
/// Clip `self` to a `RoundedRect` (`RoundedClipNode`).
pub fn RenderNode::clip_rounded_rect(
  self : RenderNode,
  outline : RoundedRect,
) -> RenderNode {
  RoundedClipNode::new(self, outline).as_gsk_render_node()
}

///|
/// Wrap `self` in an `OpacityNode`.
pub fn RenderNode::with_opacity(
  self : RenderNode,
  opacity : Float,
) -> RenderNode {
  OpacityNode::new(self, opacity).as_gsk_render_node()
}

///|
/// Wrap `self` in a `ShadowNode` with one or more `Shadow` layers.
pub fn RenderNode::with_shadow(
  self : RenderNode,
  shadows : ArrayView[Shadow],
) -> RenderNode {
  ShadowNode::new(self, shadows).as_gsk_render_node()
}

///|
/// Wrap `self` in a `BlurNode`.
pub fn RenderNode::with_blur(self : RenderNode, radius : Float) -> RenderNode {
  BlurNode::new(self, radius).as_gsk_render_node()
}

///|
/// Wrap `self` in a `TransformNode`.
pub fn RenderNode::with_transform(
  self : RenderNode,
  transform : Transform,
) -> RenderNode {
  TransformNode::new(self, transform~).as_gsk_render_node()
}

///|
/// Retained `Gsk.RenderNode` batch builder for assembling GPU-accelerated GTK 4
/// scene subtrees cleanly with cascade (`..`) syntax.
pub struct RenderNodeBuilder {
  priv nodes : Array[RenderNode]
}

///|
/// Create an empty `RenderNodeBuilder`.
pub fn RenderNodeBuilder::new(capacity~ : Int32 = 8) -> RenderNodeBuilder {
  let cap = if capacity > 0 { capacity } else { 0 }
  { nodes: Array(capacity=cap), }
}

///|
/// Number of child nodes currently queued in `self`.
pub fn RenderNodeBuilder::length(self : RenderNodeBuilder) -> Int32 {
  self.nodes.length()
}

///|
/// Clear queued nodes so `self` can be reused across frames.
pub fn RenderNodeBuilder::clear(self : RenderNodeBuilder) -> Unit {
  self.nodes.clear()
}

///|
/// Append an arbitrary `RenderNode`.
pub fn RenderNodeBuilder::push_node(
  self : RenderNodeBuilder,
  node : RenderNode,
) -> Unit {
  self.nodes.push(node)
}

///|
/// Append a solid-color rectangle (or rounded rectangle if `radius > 0.0F`).
pub fn RenderNodeBuilder::push_rect(
  self : RenderNodeBuilder,
  x : Float,
  y : Float,
  width : Float,
  height : Float,
  red : Float,
  green : Float,
  blue : Float,
  alpha~ : Float = 1.0F,
  radius~ : Float = 0.0F,
) -> Unit {
  self.nodes.push(
    RenderNode::rounded_color_rect(
      x,
      y,
      width,
      height,
      radius,
      red,
      green,
      blue,
      alpha~,
    ),
  )
}

///|
/// Append a rounded border node.
pub fn RenderNodeBuilder::push_border(
  self : RenderNodeBuilder,
  x : Float,
  y : Float,
  width : Float,
  height : Float,
  radius : Float,
  border_width : Float,
  red : Float,
  green : Float,
  blue : Float,
  alpha~ : Float = 1.0F,
) -> Unit {
  self.nodes.push(
    RenderNode::rounded_border(
      x,
      y,
      width,
      height,
      radius,
      border_width,
      red,
      green,
      blue,
      alpha~,
    ),
  )
}

///|
/// Append a linear-gradient rectangle (or rounded rectangle if `radius > 0.0F`).
pub fn RenderNodeBuilder::push_linear_gradient(
  self : RenderNodeBuilder,
  x : Float,
  y : Float,
  width : Float,
  height : Float,
  start_x : Float,
  start_y : Float,
  end_x : Float,
  end_y : Float,
  stops : ArrayView[ColorStop],
  radius~ : Float = 0.0F,
) -> Unit {
  self.nodes.push(
    RenderNode::linear_gradient(
      x,
      y,
      width,
      height,
      start_x,
      start_y,
      end_x,
      end_y,
      stops,
      radius~,
    ),
  )
}

///|
/// Append an outset drop shadow node.
pub fn RenderNodeBuilder::push_outset_shadow(
  self : RenderNodeBuilder,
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
  spread~ : Float = 0.0F,
  blur_radius~ : Float = 0.0F,
) -> Unit {
  self.nodes.push(
    RenderNode::outset_shadow(
      x,
      y,
      width,
      height,
      radius,
      red,
      green,
      blue,
      alpha,
      dx,
      dy,
      spread~,
      blur_radius~,
    ),
  )
}

///|
/// Append an inset shadow node.
pub fn RenderNodeBuilder::push_inset_shadow(
  self : RenderNodeBuilder,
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
  spread~ : Float = 0.0F,
  blur_radius~ : Float = 0.0F,
) -> Unit {
  self.nodes.push(
    RenderNode::inset_shadow(
      x,
      y,
      width,
      height,
      radius,
      red,
      green,
      blue,
      alpha,
      dx,
      dy,
      spread~,
      blur_radius~,
    ),
  )
}

///|
/// Append a texture node scaled to `(x, y, width, height)`.
pub fn RenderNodeBuilder::push_texture(
  self : RenderNodeBuilder,
  texture : &@Gdk.IsTexture,
  x : Float,
  y : Float,
  width : Float,
  height : Float,
) -> Unit {
  let bounds = @Graphene.Rect::new(x~, y~, width~, height~)
  self.nodes.push(TextureNode::new(texture, bounds).as_gsk_render_node())
}

///|
/// Append a complete styled rounded card (optional outset drop shadow + solid
/// fill + optional border) as retained GPU render nodes.
pub fn RenderNodeBuilder::push_card(
  self : RenderNodeBuilder,
  x : Float,
  y : Float,
  width : Float,
  height : Float,
  radius : Float,
  fill : @Gdk.RGBA,
  border_width~ : Float = 0.0F,
  border_color? : @Gdk.RGBA,
  shadow_color? : @Gdk.RGBA,
  shadow_dx~ : Float = 0.0F,
  shadow_dy~ : Float = 4.0F,
  shadow_spread~ : Float = 0.0F,
  shadow_blur~ : Float = 12.0F,
) -> Unit {
  let outline = RoundedRect::from_rect(x, y, width, height, radius~)
  match shadow_color {
    Some(sc) =>
      self.nodes.push(
        OutsetShadowNode::new(
          outline, sc, shadow_dx, shadow_dy, shadow_spread, shadow_blur,
        ).as_gsk_render_node(),
      )
    None => ()
  }
  self.nodes.push(
    RenderNode::rounded_color_rect(
      x,
      y,
      width,
      height,
      radius,
      fill.red(),
      fill.green(),
      fill.blue(),
      alpha=fill.alpha(),
    ),
  )
  match border_color {
    Some(bc) =>
      if border_width > 0.0F {
        self.nodes.push(
          BorderNode::new(
            outline,
            [border_width, border_width, border_width, border_width],
            [bc, bc, bc, bc],
          ).as_gsk_render_node(),
        )
      }
    None => ()
  }
}

///|
/// Finalize the queued nodes into a single retained `RenderNode` (returns
/// `None` if empty, the sole node directly when `length == 1`, or a
/// `ContainerNode` when `length > 1`).
pub fn RenderNodeBuilder::build(self : RenderNodeBuilder) -> RenderNode? {
  match self.nodes.length() {
    0 => None
    1 => Some(self.nodes[0])
    _ => Some(RenderNode::container(self.nodes))
  }
}
