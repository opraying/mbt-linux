///|
test "secret: Value creation, text/content-type roundtrip, Schema enums/flags" {
  let val = @Secret.Value::new("mbt-wave3a-token", -1L, "text/plain")
  assert_eq(val.text(), Some("mbt-wave3a-token"))
  assert_eq(val.content_type(), "text/plain")
  assert_eq(@Secret.SchemaAttributeType::GString.to_raw(), 0)
  assert_eq(@Secret.SchemaAttributeType::Integer.to_raw(), 1)
  assert_eq(@Secret.SchemaAttributeType::Boolean.to_raw(), 2)
  assert_true(@Secret.SchemaFlags::empty().is_empty())
}

///|
test "secret: Schema::for_attributes and headless-safe try_password_* helpers, 0 leaks" {
  let before_boxed = @LinuxRuntime.live_boxed()
  fn scope() -> Unit raise {
    let schema = @Secret.Schema::for_attributes(
      "org.opraying.linux.test",
      ["service", "account"],
    )
    assert_true(schema.as_boxed().addr() != 0UL)

    let attrs = [("service", "holt.test"), ("account", "alice")]
    if !@Secret.is_service_available() {
      let r1 : Result[Bool, @LinuxRuntime.GError] = try
        Ok(
          @Secret.try_password_store(
            attrs,
            "test",
            "s3cr3t",
            schema~,
          ),
        )
      catch {
        e => Err(e)
      }
      match r1 {
        Err(e) => assert_true(e.is_unavailable())
        Ok(_) => abort("expected Err when Secret Service is unavailable")
      }
      let r2 : Result[String?, @LinuxRuntime.GError] = try
        Ok(@Secret.try_password_lookup(attrs, schema~))
      catch {
        e => Err(e)
      }
      match r2 {
        Err(e) => assert_true(e.is_unavailable())
        Ok(_) => abort("expected Err when Secret Service is unavailable")
      }
      let r3 : Result[Bool, @LinuxRuntime.GError] = try
        Ok(@Secret.try_password_clear(attrs, schema~))
      catch {
        e => Err(e)
      }
      match r3 {
        Err(e) => assert_true(e.is_unavailable())
        Ok(_) => abort("expected Err when Secret Service is unavailable")
      }
    }
  }
  scope()
  assert_eq(@LinuxRuntime.live_boxed(), before_boxed)
}