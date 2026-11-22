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
