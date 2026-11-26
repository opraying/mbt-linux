///|
test "gsk: Transform identity, parse out-param, transfer-full chain, enums" {
  let before = @LinuxRuntime.live_boxed()
  fn scope() -> Unit raise {
    let t = @Gsk.Transform::new()
    assert_eq(t.category(), @Gsk.TransformCategory::Identity)
    assert_eq(t.to_str(), "none")
    let parsed = @Gsk.Transform::parse("translate(10, 20) scale(2)")
    assert_true(parsed is Some(_))
    assert_true(@Gsk.Transform::parse("not_a_transform(((") is None)
    let pt = @Graphene.Point::new(x=5.0F, y=6.0F)
    let moved = t.translate(pt).unwrap().scale(2.0F, 3.0F).unwrap()
    assert_true(!moved.to_str().is_empty())
    assert_eq(@Gsk.TransformCategory::V2dTranslate.to_raw(), 5)
    assert_eq(@Gsk.Corner::TopLeft.to_raw(), 0)
  }
  scope()
  assert_eq(@LinuxRuntime.live_boxed(), before)
}

///|
test "gsk: LNX-02/03/12 RoundedRect, Stroke::set_dash, Transform::to_2d/to_matrix, ColorNode downcast" {
  let before = @LinuxRuntime.live_boxed()
  fn scope() -> Unit raise {
    let rr = @Gsk.RoundedRect::new()
    let rect = @Graphene.Rect::new(x=0.0F, y=0.0F, width=80.0F, height=40.0F)
    ignore(rr.init_from_rect(rect, 0.0F))
    assert_true(rr.is_rectilinear())
    ignore(rr.init_from_rect(rect, 8.0F))
    assert_true(!rr.is_rectilinear())

    let stroke = @Gsk.Stroke::new(2.0F)
    stroke.set_dash(Some([4.0F, 2.0F]))
    stroke.set_dash_offset(1.0F)

    let tr = @Gsk.Transform::parse("translate(12, 34)").unwrap()
    let (xx, _yx, _xy, _yy, dx, dy) = tr.to_2d()
    assert_true(xx > 0.99F && dx > 11.9F && dy > 33.9F)
    assert_true(tr.to_matrix().is_2d())

    let _ = @Gsk.RenderNode::static_gtype()
    let _ = @Gsk.ColorNode::static_gtype()
    let _ = @Gsk.BorderNode::static_gtype()
    let rgba = @Gdk.RGBA::new(red=1.0F, green=0.0F, blue=0.0F, alpha=1.0F)
    let cn = @Gsk.ColorNode::new(rgba, rect)
    let rn = cn.as_gsk_render_node()
    assert_true(@Gsk.ColorNode::cast(rn) is Some(_))
    assert_true(@Gsk.BorderNode::cast(rn) is None)
  }
  scope()
  assert_eq(@LinuxRuntime.live_boxed(), before)
}

///|
test "gsk: P4-1 ColorStop, Shadow, RoundedRect, ContainerNode, RenderNodeBuilder, 0 leaks" {
  let before_box = @LinuxRuntime.live_boxed()
  let before_obj = @LinuxRuntime.live_gobjects()
  fn scope() -> Unit raise {
    // 1. ColorStop & Shadow field construction + readback
    let s0 = @Gsk.ColorStop::from_rgba(0.0F, 1.0F, 0.25F, 0.5F, alpha=0.8F)
    assert_eq(s0.offset(), 0.0F)
    let c0 = s0.rgba()
    assert_eq(c0.red(), 1.0F)
    assert_eq(c0.green(), 0.25F)
    assert_eq(c0.blue(), 0.5F)
    assert_eq(c0.alpha(), 0.8F)

    let s1 = @Gsk.ColorStop::with_color(
      1.0F,
      @Gdk.RGBA::new(red=0.0F, green=0.5F, blue=1.0F, alpha=1.0F),
    )
    assert_eq(s1.offset(), 1.0F)
    assert_eq(s1.rgba().blue(), 1.0F)

    let sh = @Gsk.Shadow::from_rgba(0.0F, 0.0F, 0.0F, 0.4F, 2.0F, 6.0F, 10.0F)
    assert_eq(sh.dx(), 2.0F)
    assert_eq(sh.dy(), 6.0F)
    assert_eq(sh.radius(), 10.0F)
    assert_eq(sh.rgba().alpha(), 0.4F)

    // 2. RoundedRect helpers
    let rr_uni = @Gsk.RoundedRect::from_rect(
      4.0F,
      8.0F,
      120.0F,
      64.0F,
      radius=12.0F,
    )
    assert_true(!rr_uni.is_rectilinear())
    let rr_var = @Gsk.RoundedRect::from_radii(
      0.0F, 0.0F, 100.0F, 50.0F, 8.0F, 8.0F, 0.0F, 0.0F,
    )
    assert_true(!rr_var.is_rectilinear())

    // 3. Direct RenderNode builders + ContainerNode::new
    let grad = @Gsk.RenderNode::linear_gradient(
      0.0F,
      0.0F,
      100.0F,
      50.0F,
      0.0F,
      0.0F,
      100.0F,
      50.0F,
      [s0, s1],
      radius=8.0F,
    )
    let shadowed = @Gsk.RenderNode::rounded_color_rect(
        10.0F, 10.0F, 80.0F, 40.0F, 6.0F, 0.2F, 0.4F, 0.9F,
      )
      .with_shadow([sh])
      .with_opacity(0.9F)
      .with_blur(1.5F)
      .clip_rect(0.0F, 0.0F, 120.0F, 80.0F)
    let container = @Gsk.ContainerNode::new([grad, shadowed])
    assert_eq(container.n_children(), 2U)
    assert_true(
      container.get_child(0U).node_type() ==
      @Gsk.RenderNodeType::RoundedClipNode,
    )

    // 4. RenderNodeBuilder card + texture + clear
    let px = Bytes::make(16, b'\xff')
    let tex = @Gdk.Texture::from_rgba_bytes(2, 2, px)
    let builder = @Gsk.RenderNodeBuilder::new()
    builder
    ..push_card(
      8.0F,
      8.0F,
      200.0F,
      120.0F,
      12.0F,
      @Gdk.RGBA::new(red=1.0F, green=1.0F, blue=1.0F, alpha=1.0F),
      border_width=1.0F,
      border_color=@Gdk.RGBA::new(red=0.8F, green=0.8F, blue=0.8F, alpha=1.0F),
      shadow_color=@Gdk.RGBA::new(red=0.0F, green=0.0F, blue=0.0F, alpha=0.25F),
    )
    ..push_linear_gradient(
      16.0F,
      16.0F,
      184.0F,
      24.0F,
      16.0F,
      16.0F,
      200.0F,
      16.0F,
      [s0, s1],
      radius=4.0F,
    )
    ..push_inset_shadow(
      16.0F,
      48.0F,
      184.0F,
      40.0F,
      6.0F,
      0.0F,
      0.0F,
      0.0F,
      0.2F,
      0.0F,
      2.0F,
      blur_radius=4.0F,
    )
    .push_texture(tex, 16.0F, 92.0F, 16.0F, 16.0F)
    assert_eq(builder.length(), 6)
    let root = builder.build().unwrap()
    let root_cn = @Gsk.ContainerNode::cast(root).unwrap()
    assert_eq(root_cn.n_children(), 6U)

    builder.clear()
    assert_eq(builder.length(), 0)
    assert_true(builder.build() is None)
  }
  scope()
  assert_eq(@LinuxRuntime.live_boxed(), before_box)
  assert_eq(@LinuxRuntime.live_gobjects(), before_obj)
}
