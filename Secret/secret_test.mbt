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

///|
test "secret: Schema builders, SchemaAttributeType helpers, Value::from_text, account/session overloads" {
  assert_eq(@Secret.SchemaAttributeType::GString.label(), "string")
  assert_eq(@Secret.SchemaAttributeType::Integer.label(), "integer")
  assert_eq(@Secret.SchemaAttributeType::Boolean.label(), "boolean")
  assert_eq(@Secret.SchemaAttributeType::Unknown(99).label(), "unknown")
  assert_true(@Secret.SchemaAttributeType::GString.is_string())
  assert_false(@Secret.SchemaAttributeType::GString.is_integer())
  assert_true(@Secret.SchemaAttributeType::Integer.is_integer())
  assert_true(@Secret.SchemaAttributeType::Boolean.is_boolean())

  let before_boxed = @LinuxRuntime.live_boxed()
  fn scope() -> Unit raise {
    let v = @Secret.Value::from_text("tok-123")
    assert_eq(v.text_or_empty(), "tok-123")
    assert_eq(v.content_type(), "text/plain")

    let s1 = @Secret.Schema::for_service_account("org.opraying.linux.acct")
    let s2 = @Secret.Schema::for_host_user("org.opraying.linux.host")
    let s3 = @Secret.Schema::with_dont_match_name(
      "org.opraying.linux.dmn",
      ["token"],
    )
    assert_true(s1.as_boxed().addr() != 0UL)
    assert_true(s2.as_boxed().addr() != 0UL)
    assert_true(s3.as_boxed().addr() != 0UL)

    if !@Secret.is_service_available() {
      let a1 : Result[Bool, @LinuxRuntime.GError] = try
        Ok(
          @Secret.try_password_store_account(
            "holt.test",
            "bob",
            "pw",
          ),
        )
      catch {
        e => Err(e)
      }
      assert_true(a1 is Err(_))

      let a2 : Result[String?, @LinuxRuntime.GError] = try
        Ok(@Secret.try_password_lookup_account("holt.test", "bob"))
      catch {
        e => Err(e)
      }
      assert_true(a2 is Err(_))

      let a3 : Result[Bool, @LinuxRuntime.GError] = try
        Ok(@Secret.try_password_clear_account("holt.test", "bob"))
      catch {
        e => Err(e)
      }
      assert_true(a3 is Err(_))

      let s_res : Result[Bool, @LinuxRuntime.GError] = try
        Ok(
          @Secret.try_password_store_session(
            [("token", "ephemeral")],
            "session token",
            "sec",
            schema=s3,
          ),
        )
      catch {
        e => Err(e)
      }
      assert_true(s_res is Err(_))

      let svc_res : Result[@Secret.Service, @LinuxRuntime.GError] = try
        Ok(@Secret.try_service_get())
      catch {
        e => Err(e)
      }
      assert_true(svc_res is Err(_))
    }
  }
  scope()
  assert_eq(@LinuxRuntime.live_boxed(), before_boxed)
}