///|
test "portal: ColorScheme enum, GVariant payload builders and decoders, 0 leaks" {
  let before_box = @LinuxRuntime.live_boxed()
  fn scope() -> Unit raise {
    // 1. ColorScheme encoding / decoding across (v) and v wrappers
    assert_eq(@Portal.ColorScheme::from_portal_uint(0U), NoPreference)
    assert_eq(@Portal.ColorScheme::from_portal_uint(1U), PreferDark)
    assert_eq(@Portal.ColorScheme::from_portal_uint(2U), PreferLight)

    let inner_dark = @GLib.Variant::new_uint32(1U)
    assert_eq(@Portal.decode_settings_color_scheme(inner_dark), PreferDark)
    let wrapped_v = @GLib.Variant::new_variant(@GLib.Variant::new_uint32(2U))
    assert_eq(@Portal.decode_settings_color_scheme(wrapped_v), PreferLight)
    let tuple_v = @GLib.Variant::from_tuple([
      @GLib.Variant::new_variant(@GLib.Variant::new_uint32(1U)),
    ])
    assert_eq(@Portal.decode_settings_color_scheme(tuple_v), PreferDark)

    // 2. Notification payload (sa{sv})
    let notif = @Portal.build_notification_variant(
      "mbt-id-1",
      "Build Done",
      body="Wave 2 compiled cleanly",
      priority="normal",
    )
    assert_eq(notif.type_string(), "(sa{sv})")
    assert_eq(notif.get_child_value(0UL).as_string(), Some("mbt-id-1"))
    let props = notif.get_child_value(1UL).as_dict().unwrap()
    assert_eq(props.get("title").unwrap().as_string(), Some("Build Done"))
    assert_eq(
      props.get("body").unwrap().as_string(),
      Some("Wave 2 compiled cleanly"),
    )
    assert_eq(props.get("priority").unwrap().as_string(), Some("normal"))

    // 3. OpenURI & FileChooser options (a{sv}) + request object path reply (o)
    let uri_opts = @Portal.build_open_uri_options(
        writable=true,
        handle_token="tok_uri",
      )
      .as_dict()
      .unwrap()
    assert_eq(uri_opts.get("writable").unwrap().as_bool(), Some(true))
    assert_eq(
      uri_opts.get("handle_token").unwrap().as_string(),
      Some("tok_uri"),
    )

    let fc_opts = @Portal.build_open_file_options(
        multiple=true,
        directory=false,
        accept_label="Choose Project",
        handle_token="tok_open",
      )
      .as_dict()
      .unwrap()
    assert_eq(fc_opts.get("multiple").unwrap().as_bool(), Some(true))
    assert_eq(
      fc_opts.get("accept_label").unwrap().as_string(),
      Some("Choose Project"),
    )
    assert_eq(
      fc_opts.get("handle_token").unwrap().as_string(),
      Some("tok_open"),
    )

    let save_opts = @Portal.build_save_file_options(
        current_name="report.pdf",
        current_folder="/tmp",
        accept_label="Save Here",
        handle_token="tok_save",
      )
      .as_dict()
      .unwrap()
    assert_eq(
      save_opts.get("current_name").unwrap().as_string(),
      Some("report.pdf"),
    )
    assert_eq(save_opts.get("current_folder").unwrap().type_string(), "ay")
    assert_eq(
      save_opts.get("current_folder").unwrap().data_as_bytes(),
      @LinuxRuntime.utf8_cstr("/tmp"),
    )
    assert_eq(
      save_opts.get("accept_label").unwrap().as_string(),
      Some("Save Here"),
    )
    assert_eq(
      save_opts.get("handle_token").unwrap().as_string(),
      Some("tok_save"),
    )

    assert_eq(
      @Portal.portal_request_path(":1.42", "tok_0"),
      "/org/freedesktop/portal/desktop/request/1_42/tok_0",
    )

    let resp_v = @GLib.Variant::tuple_of([
      0U,
      @GLib.Variant::dict_of([("uris", ["file:///tmp/a.txt"])]),
    ])
    let (resp_code, resp_map) = @Portal.decode_portal_response(resp_v).unwrap()
    assert_eq(resp_code, 0U)
    assert_eq(
      resp_map.get("uris").unwrap().as_strv(),
      Some(["file:///tmp/a.txt"]),
    )

    let req_reply = @GLib.Variant::from_tuple([
      @GLib.Variant::new_object_path(
        "/org/freedesktop/portal/desktop/request/1/t0",
      ),
    ])
    assert_eq(
      @Portal.decode_request_handle(req_reply),
      Some("/org/freedesktop/portal/desktop/request/1/t0"),
    )

    // 4. LNX-11 Extended Portal payload builders & decoders
    let sc_opts = @Portal.build_screenshot_options(
        interactive=true,
        modal=false,
        handle_token="tok_shot",
      )
      .as_dict()
      .unwrap()
    assert_eq(sc_opts.get("interactive").unwrap().as_bool(), Some(true))
    assert_eq(sc_opts.get("modal").unwrap().as_bool(), Some(false))
    assert_eq(
      @Portal.extract_screenshot_uri(
        Map([("uri", @GLib.Variant::from_string("file:///tmp/shot.png"))]),
      ),
      Some("file:///tmp/shot.png"),
    )

    let inh_opts = @Portal.build_inhibit_options(
        reason="Rendering video",
        handle_token="tok_inh",
      )
      .as_dict()
      .unwrap()
    assert_eq(
      inh_opts.get("reason").unwrap().as_string(),
      Some("Rendering video"),
    )

    let bg_opts = @Portal.build_background_options(
        reason="Sync",
        autostart=true,
        commandline=["mbt-app", "--bg"],
        handle_token="tok_bg",
      )
      .as_dict()
      .unwrap()
    assert_eq(bg_opts.get("autostart").unwrap().as_bool(), Some(true))
    assert_eq(
      bg_opts.get("commandline").unwrap().as_strv(),
      Some(["mbt-app", "--bg"]),
    )

    let sc_src_opts = @Portal.build_screencast_select_sources_options(
        types=3U,
        multiple=true,
        cursor_mode=4U,
        persist_mode=2U,
        handle_token="tok_sc",
      )
      .as_dict()
      .unwrap()
    assert_eq(sc_src_opts.get("types").unwrap().as_uint32(), Some(3U))
    assert_eq(sc_src_opts.get("multiple").unwrap().as_bool(), Some(true))

    let shortcuts_v = @Portal.build_shortcuts_variant([
      @Portal.ShortcutSpec::new(
        "toggle-palette",
        "Toggle Command Palette",
        preferred_trigger="<Ctrl><Shift>P",
      ),
    ])
    assert_eq(shortcuts_v.type_string(), "a(sa{sv})")
    assert_eq(shortcuts_v.n_children(), 1UL)

    let sc_changed = @GLib.Variant::tuple_of([
      "org.freedesktop.appearance",
      "color-scheme",
      @GLib.Variant::new_variant(@GLib.Variant::new_uint32(1U)),
    ])
    let (ns, k, val) = @Portal.decode_setting_changed(sc_changed).unwrap()
    assert_eq(ns, "org.freedesktop.appearance")
    assert_eq(k, "color-scheme")
    assert_eq(val.as_uint32(), Some(1U))

    let a11y_changed = @GLib.Variant::from_tuple([
      @GLib.Variant::new_string("org.a11y.Status"),
      @GLib.Variant::dict_of([("ScreenReaderEnabled", true)]),
      @GLib.Variant::from_strv([]),
    ])
    assert_eq(
      @Portal.decode_a11y_screen_reader_changed(a11y_changed),
      Some(true),
    )
  }
  scope()
  assert_eq(@LinuxRuntime.live_boxed(), before_box)
}

///|
test "portal: live session D-Bus async ListNames when DBUS_SESSION_BUS_ADDRESS is set" {
  if @GLib.getenv("DBUS_SESSION_BUS_ADDRESS") is None {
    return
  }
  let before_obj = @LinuxRuntime.live_gobjects()
  let before_box = @LinuxRuntime.live_boxed()
  let before_cls = @LinuxRuntime.live_closures()
  let got_dbus : Ref[Bool] = { val: false, }
  let got_resp_code : Ref[UInt32] = { val: 99U, }
  let got_resp_uris : Ref[Array[String]] = { val: [], }
  let sr_enabled : Ref[Bool] = { val: true, }
  let a11y_active_before : Ref[Bool] = { val: false, }
  let a11y_active_after : Ref[Bool] = { val: true, }
  let got_setting : Ref[(String, String, UInt32)?] = { val: None, }
  let got_shortcut : Ref[(String, String, UInt64)?] = { val: None, }
  @LinuxRuntime.try_run_async(async fn() raise @LinuxRuntime.GError {
    let client = @Portal.PortalClient::connect_session_async()
    let reply = client
      .connection()
      .call_method_async(
        Some("org.freedesktop.DBus"),
        "/org/freedesktop/DBus",
        "org.freedesktop.DBus",
        "ListNames",
        reply_type=@GLib.VariantType::new("(as)"),
      )
    if reply.type_string() == "(as)" && reply.n_children() >= 1UL {
      match reply.get_child_value(0UL).as_strv() {
        Some(names) => got_dbus.val = names.contains("org.freedesktop.DBus")
        None => ()
      }
    }

    let unique = client.connection().unique_name().unwrap()
    let req_path = @Portal.portal_request_path(unique, "test_tok_1")
    let (code, results) = client.await_request_response_async(
      req_path,
      sender=unique,
      async fn() raise @LinuxRuntime.GError {
        @LinuxRuntime.yield_now()
        let payload = @GLib.Variant::tuple_of([
          0U,
          @GLib.Variant::dict_of([("uris", ["file:///tmp/demo.txt"])]),
        ])
        ignore(
          client
          .connection()
          .emit_signal(
            Some(unique),
            req_path,
            "org.freedesktop.portal.Request",
            "Response",
            parameters=payload,
          ),
        )
      },
    )
    got_resp_code.val = code
    match results.get("uris") {
      Some(v) => got_resp_uris.val = v.as_strv().unwrap_or([])
      None => ()
    }

    // LNX-11: Graceful headless fallback when org.a11y.Bus is unavailable
    sr_enabled.val = client.is_screen_reader_enabled()
    let a11y_sub = @Portal.watch_a11y_status(client.connection(), fn(_enabled) {

    })
    a11y_active_before.val = a11y_sub.is_active()
    a11y_sub.cancel()
    a11y_active_after.val = a11y_sub.is_active()

    // LNX-11: Settings::SettingChanged & GlobalShortcuts::Activated D-Bus signal subscriptions
    let sig_cond = @LinuxRuntime.AsyncCond::new()
    let setting_sub = client.connect_setting_changed(sender=unique, fn(
      ns,
      key,
      val,
    ) {
      got_setting.val = Some((ns, key, val.as_uint32().unwrap_or(0U)))
      sig_cond.broadcast()
    })
    let sc_sub = @Portal.connect_shortcut_activated(
      client.connection(),
      sender=unique,
      fn(sh, id, ts, _opts) {
        got_shortcut.val = Some((sh, id, ts))
        sig_cond.broadcast()
      },
    )
    // Allow GDBusConnection worker thread to register AddMatch rules on dbus-daemon
    // before emitting signals on the bus.
    ignore(client.connection().flush_sync())
    @LinuxRuntime.sleep_ms(50)
    ignore(
      client
      .connection()
      .emit_signal(
        Some(unique),
        @Portal.desktop_portal_path,
        "org.freedesktop.portal.Settings",
        "SettingChanged",
        parameters=@GLib.Variant::tuple_of([
          "org.freedesktop.appearance",
          "color-scheme",
          @GLib.Variant::new_variant(@GLib.Variant::new_uint32(1U)),
        ]),
      ),
    )
    ignore(
      client
      .connection()
      .emit_signal(
        Some(unique),
        @Portal.desktop_portal_path,
        "org.freedesktop.portal.GlobalShortcuts",
        "Activated",
        parameters=@GLib.Variant::from_tuple([
          @GLib.Variant::new_object_path(
            "/org/freedesktop/portal/desktop/session/1/s1",
          ),
          @GLib.Variant::new_string("toggle-palette"),
          @GLib.Variant::new_uint64(12345UL),
          @GLib.Variant::dict_of([]),
        ]),
      ),
    )
    ignore(client.connection().flush_sync())
    let _ = @LinuxRuntime.with_timeout_ms(2000, async fn() {
      while got_setting.val is None || got_shortcut.val is None {
        sig_cond.wait()
      }
    }) catch {
      _ => None
    }
    setting_sub.cancel()
    sc_sub.cancel()
  })
  assert_true(got_dbus.val)
  assert_eq(got_resp_code.val, 0U)
  assert_eq(got_resp_uris.val, ["file:///tmp/demo.txt"])
  assert_true(!sr_enabled.val)
  assert_true(a11y_active_before.val)
  assert_true(!a11y_active_after.val)
  assert_eq(
    got_setting.val,
    Some(("org.freedesktop.appearance", "color-scheme", 1U)),
  )
  assert_eq(
    got_shortcut.val,
    Some(
      (
        "/org/freedesktop/portal/desktop/session/1/s1", "toggle-palette", 12345UL,
      ),
    ),
  )
  @LinuxRuntime.pump_glib_events_ms(0)
  assert_eq(@LinuxRuntime.live_boxed(), before_box)
  assert_eq(@LinuxRuntime.live_gobjects(), before_obj)
  assert_eq(@LinuxRuntime.live_closures(), before_cls)
}

///|
test "portal: P4-2 GlobalShortcutsSession ergonomic session-filtered activate/deactivate callbacks" {
  if @GLib.getenv("DBUS_SESSION_BUS_ADDRESS") is None {
    return
  }
  let before_obj = @LinuxRuntime.live_gobjects()
  let before_box = @LinuxRuntime.live_boxed()
  let before_cls = @LinuxRuntime.live_closures()

  let act_events : Array[(String, UInt64)] = []
  let deact_events : Array[(String, UInt64)] = []
  let palette_act : Ref[UInt64] = { val: 0UL, }
  let palette_deact : Ref[UInt64] = { val: 0UL, }
  let closed_bind_err : Ref[Bool] = { val: false, }

  let got_handle : Ref[String] = { val: "", }
  let closed_before : Ref[Bool] = { val: true, }
  let closed_after : Ref[Bool] = { val: false, }

  @LinuxRuntime.try_run_async(async fn() raise @LinuxRuntime.GError {
    let client = @Portal.PortalClient::connect_session_async()
    let unique = client.connection().unique_name().unwrap()
    let handle = "/org/freedesktop/portal/desktop/session/1/hotkeys_w21"
    let session = @Portal.GlobalShortcutsSession::from_handle(
      client,
      handle,
      sender=unique,
    )
    got_handle.val = session.handle()
    closed_before.val = session.is_closed()

    let cond = @LinuxRuntime.AsyncCond::new()
    let _ = session.on_activated(fn(id, ts) {
      act_events.push((id, ts))
      cond.broadcast()
    })
    let _ = session.on_deactivated(fn(id, ts) {
      deact_events.push((id, ts))
      cond.broadcast()
    })
    let _ = session.on_shortcut(
      "toggle-palette",
      fn(ts) {
        palette_act.val = ts
        cond.broadcast()
      },
      on_deactivate=fn(ts) {
        palette_deact.val = ts
        cond.broadcast()
      },
    )

    ignore(client.connection().flush_sync())
    @LinuxRuntime.sleep_ms(50)

    // Emit signal for a DIFFERENT session (must be ignored by session filter)
    ignore(
      client
      .connection()
      .emit_signal(
        Some(unique),
        @Portal.desktop_portal_path,
        "org.freedesktop.portal.GlobalShortcuts",
        "Activated",
        parameters=@GLib.Variant::from_tuple([
          @GLib.Variant::new_object_path(
            "/org/freedesktop/portal/desktop/session/1/other",
          ),
          @GLib.Variant::new_string("toggle-palette"),
          @GLib.Variant::new_uint64(999UL),
          @GLib.Variant::dict_of([]),
        ]),
      ),
    )
    // Emit matching Activated & Deactivated signals for our session
    ignore(
      client
      .connection()
      .emit_signal(
        Some(unique),
        @Portal.desktop_portal_path,
        "org.freedesktop.portal.GlobalShortcuts",
        "Activated",
        parameters=@GLib.Variant::from_tuple([
          @GLib.Variant::new_object_path(handle),
          @GLib.Variant::new_string("toggle-palette"),
          @GLib.Variant::new_uint64(777UL),
          @GLib.Variant::dict_of([]),
        ]),
      ),
    )
    ignore(
      client
      .connection()
      .emit_signal(
        Some(unique),
        @Portal.desktop_portal_path,
        "org.freedesktop.portal.GlobalShortcuts",
        "Deactivated",
        parameters=@GLib.Variant::from_tuple([
          @GLib.Variant::new_object_path(handle),
          @GLib.Variant::new_string("toggle-palette"),
          @GLib.Variant::new_uint64(888UL),
          @GLib.Variant::dict_of([]),
        ]),
      ),
    )
    ignore(client.connection().flush_sync())
    let _ = @LinuxRuntime.with_timeout_ms(2000, async fn() {
      while act_events.is_empty() ||
            deact_events.is_empty() ||
            palette_deact.val == 0UL {
        cond.wait()
      }
    }) catch {
      _ => None
    }

    session.close()
    closed_after.val = session.is_closed()
    // Binding after close raises GError cleanly
    let err : @LinuxRuntime.GError? = try {
      let _ = session.bind_one("x", "desc")
      None
    } catch {
      e => Some(e)
    }
    closed_bind_err.val = err is Some(_)
  })

  assert_eq(
    got_handle.val,
    "/org/freedesktop/portal/desktop/session/1/hotkeys_w21",
  )
  assert_true(!closed_before.val)
  assert_true(closed_after.val)

  assert_eq(act_events, [("toggle-palette", 777UL)])
  assert_eq(deact_events, [("toggle-palette", 888UL)])
  assert_eq(palette_act.val, 777UL)
  assert_eq(palette_deact.val, 888UL)
  assert_true(closed_bind_err.val)
  @LinuxRuntime.pump_glib_events_ms(0)
  assert_eq(@LinuxRuntime.live_boxed(), before_box)
  assert_eq(@LinuxRuntime.live_gobjects(), before_obj)
  assert_eq(@LinuxRuntime.live_closures(), before_cls)
}
