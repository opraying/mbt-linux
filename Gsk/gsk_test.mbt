///|
test "gsk: Transform identity, parse out-param, transfer-full chain, enums" {
  let before = @LinuxRuntime.live_boxed()
  fn scope() -> Unit raise {
    let t = @Gsk.Transform::new()
    assert_eq(t.get_category(), @Gsk.TransformCategory::Identity)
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
