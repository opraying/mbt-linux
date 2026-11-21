///|
#borrow(name)
extern "C" fn portal_getenv_ffi(name : Bytes) -> UInt64 = "getenv"

///|
test "portal: ColorScheme enum, GVariant payload builders and decoders, 0 leaks" {
  let before_box = @GtkRuntime.live_boxed()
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
    let uri_opts = @Portal.build_open_uri_options(writable=true).as_dict().unwrap()
    assert_eq(uri_opts.get("writable").unwrap().as_bool(), Some(true))

    let fc_opts = @Portal.build_open_file_options(
      multiple=true,
      directory=false,
      accept_label="Choose Project",
    ).as_dict().unwrap()
    assert_eq(fc_opts.get("multiple").unwrap().as_bool(), Some(true))
    assert_eq(
      fc_opts.get("accept_label").unwrap().as_string(),
      Some("Choose Project"),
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
  assert_eq(@GtkRuntime.live_boxed(), before_box)
}

///|
test "portal: live session D-Bus async ListNames when DBUS_SESSION_BUS_ADDRESS is set" {
  if portal_getenv_ffi(b"DBUS_SESSION_BUS_ADDRESS\x00") == 0UL {
    return
  }
  let before_obj = @GtkRuntime.live_gobjects()
  let before_box = @GtkRuntime.live_boxed()
  let got_dbus : Ref[Bool] = { val: false }
  @GtkRuntime.run_async(async fn() {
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
  })
  assert_true(got_dbus.val)
  @GtkRuntime.pump_glib_events_ms(0)
  assert_eq(@GtkRuntime.live_boxed(), before_box)
  assert_eq(@GtkRuntime.live_gobjects(), before_obj)
}
