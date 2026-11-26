///|
test "webkit: is_available() checks lazy dlopen without crashing" {
  let avail = @WebKit.is_available()
  if !avail {
    assert_eq(@WebKit.get_major_version(), 0U)
    assert_eq(@WebKit.WebView::static_gtype(), @LinuxRuntime.GType::invalid())
  } else {
    assert_true(@WebKit.get_major_version() >= 2U)
    assert_true(
      @WebKit.WebView::static_gtype() != @LinuxRuntime.GType::invalid(),
    )
  }
}

///|
test "webkit: version, Settings, WebView::new & load_html, 0 closure leaks" {
  if !@WebKit.is_available() {
    return
  }
  assert_true(@Gtk.init_check())
  assert_true(@WebKit.get_major_version() >= 2U)
  let before_cls = @LinuxRuntime.live_closures()

  fn scope() -> Unit raise {
    let settings = @WebKit.Settings::new()
    settings.set_enable_javascript(true)
    settings.set_hardware_acceleration_policy(
      @WebKit.HardwareAccelerationPolicy::Never,
    )
    assert_true(settings.enable_javascript())

    let view = @WebKit.WebView::new()
    view.set_settings(settings)
    assert_true(view.settings().enable_javascript())
    view.load_html(
      "<!doctype html><html><body><h1>MoonBit WebKit</h1></body></html>",
    )
  }

  scope()
  let _ = @LinuxRuntime.main_iterate_pending()
  assert_eq(@LinuxRuntime.live_closures(), before_cls)
}

///|
test "webkit: LNX-09 WebView::new_with_properties construct-only settings" {
  if !@WebKit.is_available() {
    return
  }
  assert_true(@Gtk.init_check())
  let settings = @WebKit.Settings::new()
  settings.set_enable_javascript(false)
  let view = @WebKit.WebView::new_with_properties([
    ("settings", @GObject.Value::from_object(Some(settings))),
  ])
  assert_true(!view.settings().enable_javascript())
}

///|
test "webkit: LNX-11 UserContentManager::on_script_message + WebView::evaluate_js_async" {
  if !@WebKit.is_available() {
    return
  }
  assert_true(@Gtk.init_check())
  let before_cls = @LinuxRuntime.live_closures()

  fn scope() -> Unit raise {
    let ucm = @WebKit.UserContentManager::new()
    let received : Array[String] = []
    let msg_done = @LinuxRuntime.AsyncCond::new()
    let sid = ucm.on_script_message("mbt", fn(val) {
      if val.is_string() {
        received.push(val.to_str())
      } else {
        received.push(val.to_json(0U))
      }
      msg_done.broadcast()
    })
    assert_true(sid != 0UL)

    let settings = @WebKit.Settings::new()
    settings.set_enable_javascript(true)
    settings.set_hardware_acceleration_policy(
      @WebKit.HardwareAccelerationPolicy::Never,
    )
    let view = @WebKit.WebView::new_with_properties([
      ("settings", @GObject.Value::from_object(Some(settings))),
      ("user-content-manager", @GObject.Value::from_object(Some(ucm))),
    ])

    let loaded = @LinuxRuntime.AsyncCond::new()
    let is_loaded : Ref[Bool] = { val: false, }
    let load_sid = view.connect_load_changed(fn(_wv, ev) {
      if ev == @WebKit.LoadEvent::Finished {
        is_loaded.val = true
        loaded.broadcast()
      }
    })

    view.load_html(
      "<!doctype html><html><body><script>window.webkit.messageHandlers.mbt.postMessage('hello-from-js');</script></body></html>",
      base_uri="https://opraying.org/",
    )

    let eval_res : Ref[Int32] = { val: 0, }
    @LinuxRuntime.try_run_async(async fn() raise @LinuxRuntime.GError {
      let _ = @LinuxRuntime.with_timeout_ms(8000, async fn() {
        while !is_loaded.val {
          loaded.wait()
        }
        while received.is_empty() {
          msg_done.wait()
        }
      }) catch {
        _ => None
      }
      let jsv = view.evaluate_js_async("40 + 2")
      eval_res.val = jsv.to_int32()
    })

    assert_true(is_loaded.val)
    assert_eq(received, ["hello-from-js"])
    assert_eq(eval_res.val, 42)
    @LinuxRuntime.disconnect(view, load_sid)
    @LinuxRuntime.disconnect(ucm, @LinuxRuntime.SignalHandlerId::from_raw(sid))
    view.terminate_web_process()
  }

  scope()
  let _ = @LinuxRuntime.main_iterate_pending()
  assert_eq(@LinuxRuntime.live_closures(), before_cls)
}

///|
test "webkit: Settings::new_app_defaults, new_with_settings, user script/style & typed JS eval" {
  if !@WebKit.is_available() {
    return
  }
  assert_true(@Gtk.init_check())
  let before_cls = @LinuxRuntime.live_closures()

  fn scope() -> Unit raise {
    let settings = @WebKit.Settings::new_app_defaults(
      javascript=true,
      developer_extras=true,
      smooth_scrolling=false,
      hardware_acceleration=@WebKit.HardwareAccelerationPolicy::Never,
    )
    assert_true(settings.enable_javascript())
    assert_true(settings.enable_developer_extras())
    assert_false(settings.enable_smooth_scrolling())

    let ucm = @WebKit.UserContentManager::new()
    let script = ucm.add_user_script("window.__mbtTag = 'injected';")
    let sheet = ucm.add_user_style_sheet("body { margin: 0; }")

    let view = @WebKit.WebView::new_with_settings(
      settings,
      user_content_manager=ucm,
    )
    let loaded = @LinuxRuntime.AsyncCond::new()
    let is_loaded : Ref[Bool] = { val: false, }
    let sid = view.on_load_finished(fn(_wv) {
      is_loaded.val = true
      loaded.broadcast()
    })
    let title_sid = view.on_title_changed(fn(_wv, _t) { () })

    view.load_html_with_base(
      "<!doctype html><html><head><title>OverlayTest</title></head><body>ok</body></html>",
      base_uri="https://opraying.org/",
    )

    let str_res : Ref[String] = { val: "", }
    let bool_res : Ref[Bool] = { val: false, }
    let int_res : Ref[Int32] = { val: 0, }
    @LinuxRuntime.try_run_async(async fn() raise @LinuxRuntime.GError {
      let _ = @LinuxRuntime.with_timeout_ms(8000, async fn() {
        while !is_loaded.val {
          loaded.wait()
        }
      }) catch {
        _ => None
      }
      str_res.val = view.eval_js_string_async("window.__mbtTag")
      bool_res.val = view.eval_js_bool_async("10 > 3")
      int_res.val = view.eval_js_int_async("21 * 2")
    })

    assert_true(is_loaded.val)
    assert_eq(str_res.val, "injected")
    assert_true(bool_res.val)
    assert_eq(int_res.val, 42)
    ucm.remove_script(script)
    ucm.remove_style_sheet(sheet)
    @LinuxRuntime.disconnect(view, sid)
    @LinuxRuntime.disconnect(view, title_sid)
    view.terminate_web_process()
  }

  scope()
  let _ = @LinuxRuntime.main_iterate_pending()
  assert_eq(@LinuxRuntime.live_closures(), before_cls)
}
