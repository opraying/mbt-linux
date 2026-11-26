///|
test "gdkpixbuf: Pixbuf creation and dimensions" {
  let pb = @GdkPixbuf.Pixbuf::new(@GdkPixbuf.Colorspace::Rgb, true, 8, 16, 12).unwrap()
  assert_eq(pb.width(), 16)
  assert_eq(pb.height(), 12)
  assert_true(pb.has_alpha())
}
