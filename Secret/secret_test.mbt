///|
test "secret: Value creation, text/content-type roundtrip, Schema enums/flags" {
  let val = @Secret.Value::new("mbt-wave3a-token", -1L, "text/plain")
  assert_eq(val.get_text(), Some("mbt-wave3a-token"))
  assert_eq(val.get_content_type(), "text/plain")
  assert_eq(@Secret.SchemaAttributeType::GString.to_raw(), 0)
  assert_eq(@Secret.SchemaAttributeType::Integer.to_raw(), 1)
  assert_eq(@Secret.SchemaAttributeType::Boolean.to_raw(), 2)
  assert_true(@Secret.SchemaFlags::empty().is_empty())
}
