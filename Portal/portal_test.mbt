///|
#borrow(name)
extern "C" fn portal_getenv_ffi(name : Bytes) -> UInt64 = "g_getenv"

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
    let tuple_v = @GLib.Variant::from_tuple([@GLib.Variant::new_variant(@GLib.Variant::new_uint32(1U))])
    assert_eq(@Portal.decode_settings_color_scheme(tuple_v), PreferDark)

    // 2. Notification payload (sa{sv})
    let notif = @Portal.build_notification_variant(
      "mbt-id-1",
      "Build Done",
      body="Wave 2 compiled cleanly",
      priority="normal",
    )
    assert_eq(notif.get_type_string(), "(sa{sv})")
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
    ).as_dict().unwrap()
    assert_eq(uri_opts.get("writable").unwrap().as_bool(), Some(true))
    assert_eq(uri_opts.get("handle_token").unwrap().as_string(), Some("tok_uri"))

    let fc_opts = @Portal.build_open_file_options(
      multiple=true,
      directory=false,
      accept_label="Choose Project",
      handle_token="tok_open",
    ).as_dict().unwrap()
    assert_eq(fc_opts.get("multiple").unwrap().as_bool(), Some(true))
    assert_eq(
      fc_opts.get("accept_label").unwrap().as_string(),
      Some("Choose Project"),
    )
    assert_eq(fc_opts.get("handle_token").unwrap().as_string(), Some("tok_open"))

    let save_opts = @Portal.build_save_file_options(
      current_name="report.pdf",
      current_folder="/tmp",
      accept_label="Save Here",
      handle_token="tok_save",
    ).as_dict().unwrap()
    assert_eq(save_opts.get("current_name").unwrap().as_string(), Some("report.pdf"))
    assert_eq(save_opts.get("current_folder").unwrap().get_type_string(), "ay")
    assert_eq(
      save_opts.get("current_folder").unwrap().get_data_as_bytes().to_bytes(),
      @LinuxRuntime.utf8_cstr("/tmp"),
    )
    assert_eq(save_opts.get("accept_label").unwrap().as_string(), Some("Save Here"))
    assert_eq(save_opts.get("handle_token").unwrap().as_string(), Some("tok_save"))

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
      @GLib.Variant::new_object_path("/org/freedesktop/portal/desktop/request/1/t0"),
    ])
    assert_eq(
      @Portal.decode_request_handle(req_reply),
      Some("/org/freedesktop/portal/desktop/request/1/t0"),
    )
  }
  scope()
  assert_eq(@LinuxRuntime.live_boxed(), before_box)
}

///|
test "portal: live session D-Bus async ListNames when DBUS_SESSION_BUS_ADDRESS is set" {
  if portal_getenv_ffi(b"DBUS_SESSION_BUS_ADDRESS\x00") == 0UL {
    return
  }
  let before_obj = @LinuxRuntime.live_gobjects()
  let before_box = @LinuxRuntime.live_boxed()
  let before_cls = @LinuxRuntime.live_closures()
  let got_dbus : Ref[Bool] = { val: false }
  let got_resp_code : Ref[UInt] = { val: 99U }
  let got_resp_uris : Ref[Array[String]] = { val: [] }
  @LinuxRuntime.try_run_async(async fn() raise @LinuxRuntime.GError {
    let client = @Portal.PortalClient::connect_session_async()
    let reply = client.connection().call_method_async(
      Some("org.freedesktop.DBus"),
      "/org/freedesktop/DBus",
      "org.freedesktop.DBus",
      "ListNames",
      reply_type=@GLib.VariantType::new("(as)"),
    )
    if reply.get_type_string() == "(as)" && reply.n_children() >= 1UL {
      match reply.get_child_value(0UL).as_strv() {
        Some(names) => got_dbus.val = names.contains("org.freedesktop.DBus")
        None => ()
      }
    }

    let unique = client.connection().get_unique_name().unwrap()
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
          client.connection().emit_signal(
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
  })
  assert_true(got_dbus.val)
  assert_eq(got_resp_code.val, 0U)
  assert_eq(got_resp_uris.val, ["file:///tmp/demo.txt"])
  @LinuxRuntime.pump_glib_events_ms(0)
  assert_eq(@LinuxRuntime.live_boxed(), before_box)
  assert_eq(@LinuxRuntime.live_gobjects(), before_obj)
  assert_eq(@LinuxRuntime.live_closures(), before_cls)
}
