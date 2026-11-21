///|
test "graphene: Point and Size fields" {
  let p = @Graphene.Point::new(x=3.5F, y=4.5F)
  assert_eq(p.x(), 3.5F)
  assert_eq(p.y(), 4.5F)
  p.set_x(10.0F)
  assert_eq(p.x(), 10.0F)
  let s = @Graphene.Size::new(width=640.0F, height=480.0F)
  assert_eq(s.width(), 640.0F)
  assert_eq(s.height(), 480.0F)
}
