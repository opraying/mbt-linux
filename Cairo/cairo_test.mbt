///|
test "cairo: enums and flags" {
  assert_true(@Cairo.Status::Success.to_raw() == 0)
  assert_true(@Cairo.Format::Argb32.to_raw() == 0)
  assert_true(@Cairo.Operator::Over.to_raw() == 2)
}
