///|
test "jsc: Context evaluate numbers, strings, JSON objects, 0 leaks" {
  let before_obj = @LinuxRuntime.live_gobjects()
  let before_cls = @LinuxRuntime.live_closures()

  fn scope() -> Unit raise {
    let ctx = @JavaScriptCore.Context::new()
    let num = ctx.evaluate("1 + 2 * 20", -1L)
    assert_true(num.is_number())
    assert_eq(num.to_int32(), 41)

    let strv = ctx.evaluate("'MoonBit ' + 'JSC'", -1L)
    assert_true(strv.is_string())
    assert_eq(strv.to_str(), "MoonBit JSC")

    let obj = @JavaScriptCore.Value::new_from_json(
      ctx, "{\"runtime\":\"jsc\",\"ok\":true}",
    )
    assert_true(obj.is_object())
    assert_eq(obj.object_get_property("runtime").to_str(), "jsc")
    assert_true(obj.object_get_property("ok").to_boolean())
  }

  scope()
  assert_eq(@LinuxRuntime.live_gobjects(), before_obj)
  assert_eq(@LinuxRuntime.live_closures(), before_cls)
}

///|
test "jsc: Context::eval, try_eval, Value::view and typed extractors" {
  let before_obj = @LinuxRuntime.live_gobjects()
  let before_cls = @LinuxRuntime.live_closures()

  fn scope() -> Unit raise {
    let ctx = @JavaScriptCore.Context::new()
    let num = ctx.eval("20 + 22", source_uri="test://eval.js")
    assert_eq(num.as_int_opt(), Some(42))
    assert_eq(num.as_double_opt(), Some(42.0))
    assert_eq(num.as_string_opt(), None)
    assert_true(num.view() is @JavaScriptCore.ValueView::Number(_))

    let b = ctx.try_eval("true")
    assert_eq(b.as_bool_opt(), Some(true))
    assert_true(b.view() is @JavaScriptCore.ValueView::Boolean(true))

    let s = ctx.eval_to_string("'hi-' + 'jsc'")
    assert_eq(s, "hi-jsc")

    let obj = @JavaScriptCore.Value::new_from_json(ctx, "{\"a\":1}")
    assert_eq(obj.to_json_compact(), "{\"a\":1}")
    assert_true(obj.view() is @JavaScriptCore.ValueView::Object(_))

    let threw : Result[@JavaScriptCore.Value, @LinuxRuntime.GError] = try
      Ok(ctx.try_eval("throw new Error('boom')"))
    catch {
      e => Err(e)
    }
    assert_true(threw is Err(_))
  }

  scope()
  assert_eq(@LinuxRuntime.live_gobjects(), before_obj)
  assert_eq(@LinuxRuntime.live_closures(), before_cls)
}
