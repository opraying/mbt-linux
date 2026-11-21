///|
test "pango: Alignment and FontDescription" {
  let fd = @Pango.FontDescription::from_string("Sans Bold 14")
  assert_eq(fd.get_family(), Some("Sans"))
  assert_eq(@Pango.Alignment::Center.to_raw(), 1)
}
