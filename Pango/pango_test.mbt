///|
test "pango: Alignment and FontDescription" {
  let fd = @Pango.FontDescription::from_string("Sans Bold 14")
  assert_eq(fd.family(), Some("Sans"))
  assert_eq(@Pango.Alignment::Center.to_raw(), 1)

  // LNX-02 & LNX-03 Pango.Rectangle fields + Layout extents / index_to_pos
  let pr = @Pango.Rectangle::new(x=1, y=2, width=30, height=40)
  assert_eq(pr.x(), 1)
  assert_eq(pr.y(), 2)
  assert_eq(pr.width(), 30)
  assert_eq(pr.height(), 40)
  pr.set_width(55)
  assert_eq(pr.width(), 55)
}