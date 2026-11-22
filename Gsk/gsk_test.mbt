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