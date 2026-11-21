///|
test "gdkpixbuf: Pixbuf creation and dimensions" {
  let pb = @GdkPixbuf.Pixbuf::new(@GdkPixbuf.Colorspace::Rgb, true, 8, 16, 12).unwrap()
  assert_eq(pb.get_width(), 16)
  assert_eq(pb.get_height(), 12)
  assert_true(pb.get_has_alpha())
}
