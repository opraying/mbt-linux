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

  // LNX-02 & LNX-12 Rect::new(x, y, width, height) + Matrix::init_from_float
  let r = @Graphene.Rect::new(x=10.0F, y=20.0F, width=100.0F, height=50.0F)
  assert_eq(r.x(), 10.0F)
  assert_eq(r.y(), 20.0F)
  assert_eq(r.width(), 100.0F)
  assert_eq(r.height(), 50.0F)

  let m = @Graphene.Matrix::new().init_from_float([
    1.0F, 0.0F, 0.0F, 0.0F,
    0.0F, 1.0F, 0.0F, 0.0F,
    0.0F, 0.0F, 1.0F, 0.0F,
    5.0F, 6.0F, 0.0F, 1.0F,
  ])
  assert_true(m.is_2d())
}
